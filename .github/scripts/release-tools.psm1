# What the release workflows decide and publish. The release texts are in release-page.psm1, and the notes in release-notes.psm1.
# Everything runs in PowerShell 7 with the repo as the current folder. Tests: *.Tests.ps1 next to this file.
$ErrorActionPreference = 'Stop'

Import-Module (Join-Path $PSScriptRoot '../actions/build-mod/ModParts.psm1')
Import-Module (Join-Path $PSScriptRoot 'release-page.psm1')

$CoreFile = 'scripts/!mods_preload/mod_reforged.nut'
$AssetsFile = 'scripts/!mods_preload/mod_reforged_assets/mod_reforged_assets_registration.nut'
$VersionPattern = '(?<=\bVersion\s*=\s*")[^"]+'
$RequiredAssetsPattern = '(?<="mod_reforged_assets\s*>=\s*)[^"\s]+'
$StablePattern = '^\d+\.\d+\.\d+$'

# Where the mods that core requires are released
$RequiredModRepos = @{
	mod_msu = 'MSUTeam/MSU'
	mod_modern_hooks = 'MSUTeam/Modern-Hooks'
	mod_nested_tooltips = 'MSUTeam/nested-tooltips'
	mod_modular_vanilla = 'Battle-Modders/mod_modular_vanilla'
	mod_dynamic_perks = 'Battle-Modders/Dynamic-Perks-Framework'
	mod_dynamic_spawns = 'Battle-Modders/Dynamic-Spawns-Framework'
	mod_item_tables = 'Battle-Modders/Item-Tables-Framework'
	mod_upd = 'Battle-Modders/Unified-Perk-Descriptions'
	mod_stack_based_skills = 'Battle-Modders/stack-based-skills'
}
# Not checked: the game itself, and Reforged's own assets, which are released together with core
$UncheckedMods = '^(vanilla|dlc_\w+|mod_reforged_assets)$'

# The only release of the dev build that may become public. All others are for testing and stay drafts.
$PublicDevTag = 'dev-latest'

# ---------- GitHub ----------

# Lists are returned completely, whatever their number of pages
function Invoke-GitHubApi([string]$Method, [string]$Path, $Body, [string]$Token = $env:GH_TOKEN) {
	$options = @{
		Method = $Method
		Uri = "https://api.github.com/$Path"
		Headers = @{
			Authorization = "Bearer $Token"
			Accept = 'application/vnd.github+json'
			'X-GitHub-Api-Version' = '2022-11-28'
		}
	}
	if ($null -ne $Body) {
		$options.Body = [Text.Encoding]::UTF8.GetBytes((ConvertTo-Json $Body -Depth 10))
		$options.ContentType = 'application/json; charset=utf-8'
	}
	if ($Method -eq 'GET') {
		$options.FollowRelLink = $true
		$options.PreserveAuthorizationOnRedirect = $true # otherwise only the first page is requested with the token
		$options.MaximumRetryCount = 3
		$options.RetryIntervalSec = 3
	}
	Invoke-RestMethod @options | ForEach-Object { $_ }
}

# Drafts are only included if the token has write access
function Get-Releases([string]$Repo, [string]$Token = $env:GH_TOKEN) {
	Invoke-GitHubApi GET "repos/$Repo/releases?per_page=100" -Token $Token
}

# The release of a tag, or nothing. Works for drafts too, which GitHub doesn't find by tag.
function Select-Release($Releases, [string]$Tag) {
	$found = @($Releases | Where-Object { $_ -and $_.tag_name -ceq $Tag })
	if ($found.Count -gt 1) { throw "There are $($found.Count) releases or drafts for $Tag. Delete the wrong ones." }
	return $found | Select-Object -First 1
}

function Get-ReleaseZips($Release) {
	# An interrupted upload leaves a file that is not in the state "uploaded"
	return @($Release.assets | Where-Object { $_ -and $_.state -eq 'uploaded' -and $_.name -like '*.zip' })
}

# Without its tag in every edit, GitHub changes the tag of a draft to "untagged-..."
function Edit-Release([string]$Repo, $Release, [string]$Tag, [hashtable]$Changes, [string]$Token = $env:GH_TOKEN) {
	$edited = Invoke-GitHubApi PATCH "repos/$Repo/releases/$($Release.id)" (@{ tag_name = $Tag } + $Changes) -Token $Token
	if ($edited.tag_name -cne $Tag) { throw "The release $Tag in $Repo now has the tag $($edited.tag_name)." }
	return $edited
}

# Uploads a zip, replacing a file with the same name
function Send-ReleaseZip([string]$Repo, $Release, [string]$Path, [string]$Token = $env:GH_TOKEN) {
	$name = Split-Path $Path -Leaf
	foreach ($old in @($Release.assets | Where-Object { $_ -and $_.name -ceq $name })) {
		Invoke-GitHubApi DELETE "repos/$Repo/releases/assets/$($old.id)" -Token $Token | Out-Null
	}
	Write-Host "Uploading $name to $Repo"
	$uri = "https://uploads.github.com/repos/$Repo/releases/$($Release.id)/assets?name=$([uri]::EscapeDataString($name))"
	$uploaded = Invoke-RestMethod -Method POST -Uri $uri -InFile $Path -ContentType 'application/zip' -Headers @{ Authorization = "Bearer $Token" }
	if ($uploaded.name -cne $name) { throw "GitHub stored $name as $($uploaded.name)." }
}

function Remove-OtherZips([string]$Repo, $Release, [string[]]$Keep, [string]$Token = $env:GH_TOKEN) {
	foreach ($asset in @($Release.assets | Where-Object { $_ -and $_.name -cnotin $Keep })) {
		Write-Host "Deleting $($asset.name)"
		Invoke-GitHubApi DELETE "repos/$Repo/releases/assets/$($asset.id)" -Token $Token | Out-Null
	}
}

function Find-Tag([string]$Repo, [string]$Tag) {
	# This also returns tags that only start with the name
	Invoke-GitHubApi GET "repos/$Repo/git/matching-refs/tags/$Tag" | Where-Object { $_.ref -ceq "refs/tags/$Tag" }
}

function Set-Tag([string]$Repo, [string]$Tag, [string]$Commit) {
	$current = Find-Tag $Repo $Tag
	if (-not $current) {
		Invoke-GitHubApi POST "repos/$Repo/git/refs" @{ ref = "refs/tags/$Tag"; sha = $Commit } | Out-Null
	}
	elseif ($current.object.sha -ne $Commit) {
		Invoke-GitHubApi PATCH "repos/$Repo/git/refs/tags/$Tag" @{ sha = $Commit; force = $true } | Out-Null
	}
}

# ---------- Versions ----------

function Select-StableVersions($Releases) {
	$Releases | Where-Object { $_ -and -not $_.draft -and -not $_.prerelease -and $_.tag_name -match $StablePattern } |
		ForEach-Object tag_name | Sort-Object { [semver]$_ } -Descending
}

function Test-Satisfies([string]$Version, [string]$Required) {
	return [bool]$Version -and [semver]$Version -ge [semver]$Required
}

function Get-Match([string]$Text, [string]$Pattern, [string]$What) {
	$match = [regex]::Match($Text, $Pattern)
	if (-not $match.Success) { throw "Found no $What." }
	return $match.Value
}

# The versions in the mod files of a commit
function Get-ModInfo([string]$Commit) {
	$core = (git show "${Commit}:$CoreFile") -join "`n"
	if ($LASTEXITCODE) { throw "Could not read $CoreFile of $Commit." }
	$assets = (git show "${Commit}:$AssetsFile") -join "`n"
	if ($LASTEXITCODE) { throw "Could not read $AssetsFile of $Commit." }
	return @{
		Core = Get-Match $core $VersionPattern "version in $CoreFile"
		Assets = Get-Match $assets $VersionPattern "version in $AssetsFile"
		RequiredAssets = Get-Match $core $RequiredAssetsPattern "required assets version in $CoreFile"
		RequiredMods = @(Read-RequiredMods $core)
	}
}

# The entries of the list requiredMods, for example "mod_msu >= 1.9.0". Modern Hooks also allows a name and a note
# after that: "mod_msu >= 1.9.0 (MSU) [Get it from NexusMods]"
function Read-RequiredMods([string]$Core) {
	# Entries can contain a ] or // in their note, so strings are always read as a whole
	$code = $Core -replace '("[^"\n]*")|//.*|/\*[\s\S]*?\*/', '$1'
	$list = Get-Match $code '(?<=\brequiredMods\s*=\s*\[)(?:"[^"]*"|[^\]"])+' "list requiredMods in $CoreFile"
	[regex]::Matches($list, '"([^"]*)"') | ForEach-Object { $_.Groups[1].Value }
}

# One message for each required mod that players can't download in the required version
function Get-RequirementProblems([string[]]$RequiredMods) {
	foreach ($entry in $RequiredMods) {
		$match = [regex]::Match($entry, '^(?<id>\w+)(\s*>=\s*(?<version>[^\s(\[]+))?(\s*\(.+?\))?(\s*\[.+\])?$')
		$id = $match.Groups['id'].Value
		$required = $match.Groups['version'].Value
		if ($id -match $UncheckedMods) { continue }
		if (-not $id -or ($required -and -not ($required -as [semver]))) {
			"The check of the required mods can't read '$entry'."
			continue
		}
		$repo = $RequiredModRepos[$id]
		if (-not $repo) {
			"Core requires $id, but its repo is not in the list RequiredModRepos in release-tools.psm1."
			continue
		}
		# Prereleases only count if one is asked for
		$published = Get-Releases $repo | Where-Object { -not $_.draft -and (-not $_.prerelease -or $required -like '*-*') } |
			ForEach-Object { $_.tag_name -replace '^v' -as [semver] } | Sort-Object -Descending | Select-Object -First 1
		if (-not $published) { "Core requires $entry, but $repo has no published version." }
		elseif ($required -and $published -lt [semver]$required) { "Core requires $entry, but the newest published version in $repo is $published." }
	}
}

function Test-Ancestor([string]$Ancestor, [string]$Commit) {
	git merge-base --is-ancestor $Ancestor $Commit
	$code = $LASTEXITCODE
	$global:LASTEXITCODE = 0 # 1 only means "no", but would fail the workflow step
	if ($code -gt 1) { throw "Could not compare $Ancestor with $Commit." }
	return $code -eq 0
}

# The newest published stable release in the history of a commit
function Get-PublishedStable($Releases, [string]$Commit) {
	foreach ($version in Select-StableVersions $Releases) {
		if (Test-Ancestor "refs/tags/$version" $Commit) { return $version }
	}
	throw "Found no published stable release in the history of $Commit."
}

function Get-CommitSha([string]$Name) {
	$sha = git rev-parse --verify --quiet "$Name^{commit}"
	$code = $LASTEXITCODE
	$global:LASTEXITCODE = 0
	if ($code) { return '' }
	return $sha
}

function Get-ZipUrl($Release, [string]$Prefix) {
	$zip = Get-ReleaseZips $Release | Where-Object { $_.name.StartsWith($Prefix) } | Select-Object -First 1
	if (-not $zip) { throw "Release $($Release.tag_name) has no $Prefix zip." }
	return $zip.browser_download_url
}

# ---------- Dev build ----------

# The state of a dev release from before states existed
function New-SeedState($Release, [string]$Commit, [string]$Stable) {
	$state = @{ commit = $Commit; stable = $Stable }
	foreach ($part in 'core', 'assets') {
		$zip = Get-ReleaseZips $Release | Where-Object { $_.name -match "^mod_reforged_$part-(?<version>.+)\.zip$" } | Select-Object -First 1
		$state[$part] = if ($zip) { @{ version = $zip.name -replace "^mod_reforged_$part-|\.zip$"; zip = $zip.name } } else { @{ version = ''; zip = $null } }
	}
	return $state
}

# The state of a dev release, or nothing if there is none to continue
function Get-DevState($Release, [string]$TagCommit, [string]$Stable) {
	$state = ConvertFrom-StateComment $Release.body
	# A draft without a state is the start of a failed first run
	if ($state -or -not $Release -or $Release.draft) { return $state }
	if (-not $TagCommit) { throw "The release $($Release.tag_name) has neither a state nor a tag." }
	$isOld = Test-Ancestor $TagCommit "refs/tags/$Stable"
	return New-SeedState $Release $TagCommit ($isOld ? '' : $Stable)
}

# Which build is on the page of the dev release. Edits of the notes don't change it.
function Get-PageBuild($Release) {
	if (-not $Release) { return 'no release' }
	$state = ConvertFrom-StateComment $Release.body
	if ($state) { return "$($state.commit) $($state.core.version) $($state.assets.version)" }
	return $Release.draft ? 'unfinished draft' : 'release without a state'
}

# Published is the last public stable version. A version that is only bumped in the repo doesn't count: its dev builds
# would rank above the first ones after its release, whose number starts at 1 again.
function Get-NextDevVersion([string]$Published, [string]$Previous, [string]$Commit) {
	$number = if ($Previous -match '-dev\.(\d+)') { [int]$Matches[1] + 1 } else { 1 }
	$version = [semver]$Published
	return "$($version.Major).$($version.Minor).$($version.Patch + 1)-dev.$number+$($Commit.Substring(0, 7))"
}

# Decides what a dev build does:
#   build    make and publish new zips
#   cleanup  finish an earlier run that was interrupted after its text was published
#   delete   remove the dev release or its leftover tag, since a stable release replaced it
#   none
function New-DevPlan {
	param(
		[string]$Tag,
		[string]$Commit,
		[string]$Stable, # newest published stable release
		[string]$PublishedAssets, # newest published stable assets
		$Info, # from Get-ModInfo
		$State,
		$Release,
		[string]$TagCommit,
		$Changed # parts changed since the state's commit, or since the stable release if the state is from before it
	)
	$current = $State -and $State.stable -ceq $Stable
	$zips = @(Get-ReleaseZips $Release | ForEach-Object name)

	$plan = [ordered]@{
		action = 'none'
		tag = $Tag
		commit = $Commit
		stable = $Stable
		base = $current ? $State.commit : $Stable # the new notes are those of the commits since then
		continues = [bool]$current # whether the notes on the page are kept
		core = [ordered]@{ version = $Stable; zip = $null; build = $Changed.Core }
		assets = [ordered]@{ version = $PublishedAssets; zip = $null; build = $Changed.Assets }
	}
	foreach ($part in 'core', 'assets') {
		if (-not $current -or -not $State[$part].zip) { continue }
		$plan[$part].version = $State[$part].version
		$plan[$part].zip = $State[$part].zip
		if ($State[$part].zip -cnotin $zips) { $plan[$part].build = $true }
	}
	# Core would not load with the published assets
	if (-not $plan.assets.zip -and -not (Test-Satisfies $PublishedAssets $Info.RequiredAssets)) { $plan.assets.build = $true }

	if ($plan.core.build -or $plan.assets.build) {
		$plan.action = 'build'
		$published = @{ core = $Stable; assets = $PublishedAssets ? $PublishedAssets : $Info.Assets }
		foreach ($part in 'core', 'assets') {
			if (-not $plan[$part].build) { continue }
			$plan[$part].version = Get-NextDevVersion $published[$part] $plan[$part].version $Commit
			$plan[$part].zip = "mod_reforged_$part-$($plan[$part].version).zip"
		}
	}
	elseif (($Release -or $TagCommit) -and -not $current) {
		$plan.action = 'delete'
	}
	elseif ($Release) {
		$plan.commit = $State.commit
		$keep = @($plan.core.zip, $plan.assets.zip)
		if ($TagCommit -ne $State.commit -or @($Release.assets | Where-Object { $_ -and $_.name -cnotin $keep })) { $plan.action = 'cleanup' }
	}
	return $plan
}

function Get-DevPlan([string]$Repo, [string]$AssetsRepo, [string]$Tag, [string]$Commit) {
	$releases = @(Get-Releases $Repo)
	$assetsReleases = @(Get-Releases $AssetsRepo)
	$stable = Get-PublishedStable $releases $Commit
	$publishedAssets = Select-StableVersions $assetsReleases | Select-Object -First 1

	$release = Select-Release $releases $Tag
	$tagCommit = Get-CommitSha "refs/tags/$Tag"
	$state = Get-DevState $release $tagCommit $stable
	$base = $state -and $state.stable -ceq $stable ? $state.commit : "refs/tags/$stable"
	Write-Host "Comparing $Commit with $base"
	$plan = New-DevPlan -Tag $Tag -Commit $Commit -Stable $stable -PublishedAssets $publishedAssets -Info (Get-ModInfo $Commit) `
		-State $state -Release $release -TagCommit $tagCommit -Changed (Get-ChangedParts (Get-ChangedFiles $base $Commit))

	$plan.seen = Get-PageBuild $release
	# After a new stable release, the notes start again
	$plan.earlier = $plan.action -eq 'build' -and $plan.continues ? (Read-PageNotes $release.body) : (New-PageNotes)
	foreach ($part in 'core', 'assets') {
		$plan[$part].url = if ($plan[$part].zip) { "https://github.com/$Repo/releases/download/$Tag/$($plan[$part].zip)" }
		elseif ($part -eq 'core') { Get-ZipUrl (Select-Release $releases $stable) 'mod_reforged_core' }
		else { Get-ZipUrl (Select-Release $assetsReleases $publishedAssets) 'mod_reforged_assets' }
	}
	return $plan
}

function Edit-Text([string]$Text, [string]$Pattern, [string]$Value, [string]$What) {
	$match = [regex]::Match($Text, $Pattern)
	if (-not $match.Success) { throw "Found no $What." }
	return $Text.Remove($match.Index, $match.Length).Insert($match.Index, $Value)
}

# Writes the versions of a dev build into the mod files. Requirements are written without the commit SHA.
function Set-DevVersions([string]$ModPath, $Plan) {
	if ($Plan.core.build) {
		$path = Join-Path $ModPath $CoreFile
		$text = Edit-Text (Get-Content -LiteralPath $path -Raw) $VersionPattern $Plan.core.version "version in $CoreFile"
		# With the published assets, the requirement in the repo is already right
		if ($Plan.assets.zip) {
			$text = Edit-Text $text $RequiredAssetsPattern ($Plan.assets.version -replace '\+.*') "required assets version in $CoreFile"
		}
		Set-Content -LiteralPath $path $text -NoNewline
	}
	if ($Plan.assets.build) {
		$path = Join-Path $ModPath $AssetsFile
		$text = Edit-Text (Get-Content -LiteralPath $path -Raw) $VersionPattern $Plan.assets.version "version in $AssetsFile"
		$text = Edit-Text $text '(?<=")mod_reforged(?=")' "mod_reforged >= $($Plan.core.version -replace '\+.*')" "required core version in $AssetsFile"
		Set-Content -LiteralPath $path $text -NoNewline
	}
}

# Whether the page already belongs to this plan. Then its text was published before, for example if
# the failed job was started again, and adding the new notes would repeat them.
function Test-IsPublished($Release, $Plan) {
	$state = ConvertFrom-StateComment $Release.body
	return [bool]($state -and $state.commit -ceq $Plan.commit -and $state.core.zip -ceq $Plan.core.zip -and $state.assets.zip -ceq $Plan.assets.zip)
}

# Carries out a plan of the dev build. The text edit decides: if a run fails before it, the next run builds
# again, and if it fails after it, the next run only cleans up. FailAt simulates both.
function Publish-DevRelease([string]$Repo, $Plan, $NewNotes, [string]$ZipFolder, [string]$FailAt) {
	$isPublic = $Plan.tag -ceq $PublicDevTag
	if ($FailAt -and $isPublic) { throw "Failing on purpose is not possible for $PublicDevTag." }
	$release = Select-Release (Get-Releases $Repo) $Plan.tag

	# If a job of an old run is started again, its plan is outdated, and following it could destroy a newer build.
	# Only what this run itself can have done before it failed is allowed.
	$isPublished = $Plan.action -eq 'build' -and (Test-IsPublished $release $Plan)
	$current = Get-PageBuild $release
	$isOwnDraft = $Plan.action -eq 'build' -and $Plan.seen -eq 'no release' -and $current -eq 'unfinished draft'
	$isDeleted = $Plan.action -eq 'delete' -and $current -eq 'no release'
	if ($current -cne $Plan.seen -and -not ($isPublished -or $isOwnDraft -or $isDeleted)) {
		throw "$($Plan.tag) changed since this run started (from '$($Plan.seen)' to '$current'). Start a new run instead."
	}

	if ($Plan.action -eq 'delete') {
		if ($release) { Invoke-GitHubApi DELETE "repos/$Repo/releases/$($release.id)" | Out-Null }
		if (Find-Tag $Repo $Plan.tag) { Invoke-GitHubApi DELETE "repos/$Repo/git/refs/tags/$($Plan.tag)" | Out-Null }
		return
	}

	if ($Plan.action -eq 'build' -and -not $isPublished) {
		if (-not $NewNotes) { throw 'The new notes are missing.' }
		if (-not $release) {
			$release = Invoke-GitHubApi POST "repos/$Repo/releases" @{
				tag_name = $Plan.tag
				target_commitish = $Plan.commit
				name = 'Rolling Development Build'
				body = 'This build is being uploaded.'
				draft = $true
				prerelease = $true
			}
		}
		foreach ($part in $Plan.core, $Plan.assets) {
			if ($part.build) { Send-ReleaseZip $Repo $release (Join-Path $ZipFolder $part.zip) }
		}
		if ($FailAt -eq 'before text edit') { throw 'Failed on purpose before the text edit.' }
		# Read the page again, since it may have been edited by hand since the start of the run
		$earlier = New-PageNotes
		if ($Plan.continues) { $earlier = Read-PageNotes (Invoke-GitHubApi GET "repos/$Repo/releases/$($release.id)").body }
		Edit-Release $Repo $release $Plan.tag @{
			name = 'Rolling Development Build'
			body = Format-DevPage $Plan $NewNotes $earlier
			draft = -not $isPublic
			prerelease = $true
			make_latest = 'false'
		} | Out-Null
		if ($FailAt -eq 'after text edit') { throw 'Failed on purpose after the text edit.' }
	}

	$release = Invoke-GitHubApi GET "repos/$Repo/releases/$($release.id)" # with the new files
	Remove-OtherZips $Repo $release @($Plan.core.zip, $Plan.assets.zip)
	Set-Tag $Repo $Plan.tag $Plan.commit
}

# ---------- Stable release ----------

# Decides what the stable workflow builds. A test run isn't stopped by versions that are only bumped at a release.
function New-StablePlan {
	param(
		[string]$Tag, # empty for a test run
		[string]$Commit,
		[string]$Stable, # the published stable release before this one
		[string[]]$PublishedAssets,
		$Info,
		$Release,
		$Changed,
		[string[]]$RequirementProblems # from Get-RequirementProblems
	)
	$plan = [ordered]@{
		action = 'build'
		tag = $Tag
		commit = $Commit
		stable = $Stable
		base = $Stable
		earlier = New-PageNotes
		core = [ordered]@{ version = $Info.Core; zip = "mod_reforged_core-$($Info.Core).zip"; build = $true }
		assets = [ordered]@{ version = $Info.Assets; zip = "mod_reforged_assets-$($Info.Assets).zip"; build = $Changed.Assets }
	}
	# The core draft is created last, so with its zip it means that everything is done
	if ($Release -and (-not $Release.draft -or (Get-ReleaseZips $Release))) {
		$plan.action = 'none'
		return $plan
	}

	$problems = @(
		if ($Tag -and $Info.Core -cne $Tag) { "The tag is $Tag, but the version in $CoreFile is $($Info.Core)." }
		if ($Info.RequiredAssets -cne $Info.Assets) { "Core requires the assets $($Info.RequiredAssets), but their version in $AssetsFile is $($Info.Assets)." }
		if ($Changed.Assets -and $Info.Assets -cin $PublishedAssets) { "The assets changed since $Stable, but $($Info.Assets) is already released. Bump the assets version, and the version that core requires." }
		$RequirementProblems | Where-Object { $_ }
	)
	if ($problems -and $Tag) { throw ($problems -join "`n") }
	foreach ($problem in $problems) { Write-Warning "A release would fail: $problem" }

	if (-not ($PublishedAssets | Where-Object { Test-Satisfies $_ $Info.RequiredAssets })) { $plan.assets.build = $true }
	if (-not $plan.assets.build) { $plan.assets.zip = $null }
	return $plan
}

function Get-StablePlan([string]$Repo, [string]$AssetsRepo, [string]$Tag, [string]$Commit) {
	$releases = @(Get-Releases $Repo)
	$release = if ($Tag) { Select-Release $releases $Tag }
	$stable = Get-PublishedStable @($releases | Where-Object { $_.tag_name -cne $Tag }) $Commit
	Write-Host "Comparing $Commit with $stable"
	$info = Get-ModInfo $Commit
	$plan = New-StablePlan -Tag $Tag -Commit $Commit -Stable $stable -Info $info -Release $release `
		-RequirementProblems @(Get-RequirementProblems $info.RequiredMods) `
		-PublishedAssets @(Select-StableVersions (Get-Releases $AssetsRepo)) `
		-Changed (Get-ChangedParts (Get-ChangedFiles "refs/tags/$stable" $Commit))

	# The notes of the dev build are the start. Only those of the commits it doesn't have are new.
	$devRelease = Select-Release $releases $PublicDevTag
	$state = Get-DevState $devRelease (Get-CommitSha "refs/tags/$PublicDevTag") $stable
	if ($plan.action -eq 'build' -and $state -and $state.stable -ceq $stable) {
		$plan.base = $state.commit
		$plan.earlier = Read-PageNotes $devRelease.body
	}
	return $plan
}

# Creates a draft with one zip, or completes the draft of an earlier run
function Set-Draft([string]$Repo, [string]$Tag, [string]$Body, [string]$Zip, [string]$Token = $env:GH_TOKEN) {
	$release = Select-Release (Get-Releases $Repo $Token) $Tag
	if ($release -and -not $release.draft) { throw "$Tag is already released in $Repo." }
	$content = @{ name = $Tag; body = $Body; draft = $true; prerelease = $false }
	$release = if ($release) { Edit-Release $Repo $release $Tag $content $Token }
	else { Invoke-GitHubApi POST "repos/$Repo/releases" (@{ tag_name = $Tag } + $content) -Token $Token }
	Remove-OtherZips $Repo $release @(Split-Path $Zip -Leaf) $Token
	Send-ReleaseZip $Repo $release $Zip $Token
}

# The assets come first: a core draft with a zip tells the next run that everything is done
function Publish-StableDrafts([string]$Repo, [string]$AssetsRepo, [string]$AssetsToken, $Plan, [string]$Body, [string]$ZipFolder) {
	if (-not $Plan.tag) { throw 'A test run must not create drafts.' }
	if ($Plan.assets.build) { Set-Draft $AssetsRepo $Plan.assets.version '' (Join-Path $ZipFolder $Plan.assets.zip) $AssetsToken }
	Set-Draft $Repo $Plan.tag $Body (Join-Path $ZipFolder $Plan.core.zip)
}

# Makes sure that the assets a published core needs are public too. Returns the tag of the newest published assets.
function Publish-RequiredAssets([string]$Repo, [string]$CoreTag, [string]$AssetsRepo, [string]$AssetsToken, [switch]$DryRun) {
	$file = Invoke-GitHubApi GET "repos/$Repo/contents/$($CoreFile.Replace('!', '%21'))?ref=$CoreTag"
	$core = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($file.content))
	$required = Get-Match $core $RequiredAssetsPattern "required assets version in $CoreFile"

	$releases = @(Get-Releases $AssetsRepo $AssetsToken)
	$published = Select-StableVersions $releases | Select-Object -First 1
	if (Test-Satisfies $published $required) {
		Write-Host "Core $CoreTag requires the assets $required, and $published is published."
		return $published
	}

	$draft = Select-Release $releases $required
	if (-not $draft) { throw "Core $CoreTag requires the assets $required, but $AssetsRepo has neither a release nor a draft for them." }
	if (-not $draft.draft) { throw "The assets $required are only published as a prerelease." }
	if (@(Get-ReleaseZips $draft | Where-Object { $_.name -like 'mod_reforged_assets*' }).Count -ne 1) { throw "The assets draft $required must have exactly one assets zip." }
	if ($DryRun) {
		Write-Host "DRY RUN: would publish the assets draft $required"
		return $published
	}
	Write-Host "Publishing the assets draft $required, since core $CoreTag requires it"
	Edit-Release $AssetsRepo $draft $required @{ draft = $false; make_latest = 'true' } $AssetsToken | Out-Null
	return $required
}

# ---------- Workflow steps ----------

# Saves the plan for the other jobs, and sets the outputs that decide which jobs run
function Save-Plan($Plan, [string]$Path) {
	ConvertTo-Json $Plan -Depth 10 | Set-Content $Path
	@(
		"action=$($Plan.action)"
		"commit=$($Plan.commit)"
		"core_zip=$($Plan.core.build ? ($Plan.core.zip -replace '\.zip$') : '')"
		"assets_zip=$($Plan.assets.build ? ($Plan.assets.zip -replace '\.zip$') : '')"
		"assets_changed=$($Plan.assets.build.ToString().ToLower())"
	) | Add-Content $env:GITHUB_OUTPUT

	$lines = @("**Action: $($Plan.action)**", '', "- Commit: $($Plan.commit)", "- Based on: $($Plan.stable)")
	foreach ($part in 'core', 'assets') { $lines += "- ${part}: $($Plan[$part].version) ($($Plan[$part].build ? 'new' : 'unchanged'))" }
	$lines | Add-Content $env:GITHUB_STEP_SUMMARY
	$lines | Write-Host
}

function Read-Plan([string]$Path) {
	return Get-Content $Path -Raw | ConvertFrom-Json -AsHashtable
}

# ---------- Discord ----------

function New-DiscordMessage {
	param([string]$Role, [string]$Title, [string]$Url, [string]$Intro, [string]$Notes, [string]$CoreVersion, [string]$AssetsVersion, [string]$Footer)
	$description = $Intro
	if ($Notes) {
		$Notes = $Notes -creplace '[ \t]*\(#\d+\)' -creplace '[ \t]*\[[0-9a-f]{7,40}\]'
		$max = 3500 # Discord allows 4096 for the whole description
		if ($Notes.Length -gt $max) {
			$cut = $Notes.LastIndexOf("`n", $max)
			if ($cut -lt 0) { $cut = $max }
			$Notes = $Notes.Substring(0, $cut) + "`n... [Read More]($Url)"
		}
		$description += "`n---`n$Notes`n---"
	}
	return @{
		content = "<@&$Role>"
		embeds = @(@{
			title = $Title
			url = $Url
			description = $description
			color = 16776960 # yellow
			fields = @(
				@{ name = 'Core Version'; value = "``$CoreVersion``"; inline = $true }
				@{ name = 'Assets Version'; value = "``$AssetsVersion``"; inline = $true }
			)
			footer = @{ text = $Footer }
		})
	}
}

function Send-DiscordMessage([string]$Webhook, $Message) {
	$body = [Text.Encoding]::UTF8.GetBytes((ConvertTo-Json $Message -Depth 10))
	Invoke-RestMethod -Uri $Webhook -Method POST -Body $body -ContentType 'application/json; charset=utf-8' | Out-Null
}

Export-ModuleMember -Function *-*
