# Run with: Invoke-Pester .github/scripts (needs Pester 5 or newer)
BeforeAll {
	Import-Module "$PSScriptRoot/release-page.psm1", "$PSScriptRoot/release-tools.psm1" -Force

	$script:Old = 'a' * 40
	$script:New = 'b' * 40

	function New-Zip([string]$Name, [int]$Id = 1) {
		return [pscustomobject]@{ id = $Id; name = $Name; state = 'uploaded'; browser_download_url = "https://example.com/$Name" }
	}
	function New-TestRelease([string]$Tag, [bool]$Draft, $Assets = @(), [string]$Body = '', [int]$Id = 7) {
		return [pscustomobject]@{ id = $Id; tag_name = $Tag; draft = $Draft; prerelease = $false; body = $Body; assets = @($Assets) }
	}
	function New-State {
		return @{
			commit = $Old
			stable = '0.9.3'
			core = @{ version = '0.9.4-dev.28+aaaaaaa'; zip = 'mod_reforged_core-0.9.4-dev.28+aaaaaaa.zip' }
			assets = @{ version = '0.1.5-dev.2+aaaaaaa'; zip = 'mod_reforged_assets-0.1.5-dev.2+aaaaaaa.zip' }
		}
	}
	function New-StateRelease($State) {
		return New-TestRelease 'dev-latest' $false @((New-Zip $State.core.zip 1), (New-Zip $State.assets.zip 2)) `
			-Body "## New Changes`n### FIXES`n- Edited by hand`n$(ConvertTo-StateComment $State)"
	}
	function Get-TestDevPlan([hashtable]$Changes = @{}) {
		$options = @{
			Tag = 'dev-latest'; Commit = $New; Stable = '0.9.3'; PublishedAssets = '0.1.4'; TagCommit = $Old
			Info = @{ Core = '0.9.3'; Assets = '0.1.4'; RequiredAssets = '0.1.4' }
			Changed = @{ Core = $true; Assets = $false }
		}
		foreach ($key in $Changes.Keys) { $options[$key] = $Changes[$key] }
		return New-DevPlan @options
	}
}

Describe 'Versions' {
	It 'ranks a dev version below its stable version and numbers by value' {
		Test-Satisfies '0.1.5-dev.2+abc' '0.1.5' | Should -BeFalse
		Test-Satisfies '0.1.5' '0.1.5-dev.2' | Should -BeTrue
		Test-Satisfies '0.1.5-dev.10' '0.1.5-dev.9' | Should -BeTrue
		Test-Satisfies '' '0.1.5' | Should -BeFalse
	}
	It 'lists only published stable versions, newest first' {
		$releases = (New-TestRelease '0.9.9' $false), (New-TestRelease '0.9.10' $false), (New-TestRelease '0.9.11' $true), (New-TestRelease 'dev-latest' $false)
		Select-StableVersions $releases | Should -Be '0.9.10', '0.9.9'
	}
	It 'continues or restarts the dev number' {
		Get-NextDevVersion '0.9.3' '0.9.4-dev.28+aaaaaaa' $New | Should -Be '0.9.4-dev.29+bbbbbbb'
		Get-NextDevVersion '0.9.3' '0.9.3' $New | Should -Be '0.9.4-dev.1+bbbbbbb'
	}
}

Describe 'New-SeedState' {
	It 'is seeded from the zip names of an old release' {
		$state = New-SeedState (New-StateRelease (New-State)) $Old '0.9.3'
		$state.core.version | Should -Be '0.9.4-dev.28+aaaaaaa'
		$state.assets.zip | Should -Be 'mod_reforged_assets-0.1.5-dev.2+aaaaaaa.zip'
	}
}

Describe 'Dev plan' {
	It 'starts at 1 and uses the published assets if they did not change' {
		$plan = Get-TestDevPlan
		$plan.action | Should -Be 'build'
		$plan.base | Should -Be '0.9.3'
		$plan.core.version | Should -Be '0.9.4-dev.1+bbbbbbb'
		$plan.assets.build | Should -BeFalse
		$plan.assets.zip | Should -BeNullOrEmpty
		$plan.assets.version | Should -Be '0.1.4'
	}
	It 'continues from the state and keeps unchanged assets' {
		$state = New-State
		$plan = Get-TestDevPlan @{ State = $state; Release = New-StateRelease $state }
		$plan.base | Should -Be $Old
		$plan.core.version | Should -Be '0.9.4-dev.29+bbbbbbb'
		$plan.assets.build | Should -BeFalse
		$plan.assets.zip | Should -Be $state.assets.zip
	}
	It 'does nothing without changes' {
		$state = New-State
		$plan = Get-TestDevPlan @{ State = $state; Release = New-StateRelease $state; Changed = @{ Core = $false; Assets = $false } }
		$plan.action | Should -Be 'none'
	}
	It 'keeps the dev release while a newer stable release is only tagged' {
		# The version was already bumped for the release, but the newest published one is still 0.9.3
		$state = New-State
		$plan = Get-TestDevPlan @{
			State = $state; Release = New-StateRelease $state; Changed = @{ Core = $true; Assets = $true }
			Info = @{ Core = '0.9.4'; Assets = '0.1.5'; RequiredAssets = '0.1.5' }
		}
		$plan.core.version | Should -Be '0.9.4-dev.29+bbbbbbb'
		$plan.assets.version | Should -Be '0.1.5-dev.3+bbbbbbb'
		$plan.continues | Should -BeTrue
	}
	It 'deletes the dev release once the stable release is published' {
		$state = New-State
		$plan = Get-TestDevPlan @{ State = $state; Release = New-StateRelease $state; Stable = '0.9.4'; PublishedAssets = '0.1.5'; Changed = @{ Core = $false; Assets = $false }
			Info = @{ Core = '0.9.4'; Assets = '0.1.5'; RequiredAssets = '0.1.5' } }
		$plan.action | Should -Be 'delete'
	}
	It 'deletes a tag that was left without its release' {
		$none = @{ Core = $false; Assets = $false }
		(Get-TestDevPlan @{ Changed = $none }).action | Should -Be 'delete'
		(Get-TestDevPlan @{ Changed = $none; TagCommit = '' }).action | Should -Be 'none'
	}
	It 'offers no old assets after a stable release' {
		$state = New-State
		$plan = Get-TestDevPlan @{ State = $state; Release = New-StateRelease $state; Stable = '0.9.4'; PublishedAssets = '0.1.5'
			Info = @{ Core = '0.9.4'; Assets = '0.1.5'; RequiredAssets = '0.1.5' } }
		$plan.base | Should -Be '0.9.4'
		$plan.continues | Should -BeFalse
		$plan.core.version | Should -Be '0.9.5-dev.1+bbbbbbb'
		$plan.assets.zip | Should -BeNullOrEmpty
		$plan.assets.version | Should -Be '0.1.5'
	}
	It 'builds assets if the required ones are not published' {
		$plan = Get-TestDevPlan @{ Info = @{ Core = '0.9.4'; Assets = '0.1.5'; RequiredAssets = '0.1.5' } }
		$plan.assets.version | Should -Be '0.1.5-dev.1+bbbbbbb'
	}
	It 'never goes back to a lower version around a stable release' {
		$bumped = @{ Core = '0.9.4'; Assets = '0.1.5'; RequiredAssets = '0.1.5' }
		$state = New-State
		$tagged = Get-TestDevPlan @{ State = $state; Release = New-StateRelease $state; Info = $bumped }
		$after = Get-TestDevPlan @{ Stable = '0.9.4'; PublishedAssets = '0.1.5'; Info = $bumped }
		$versions = $state.core.version, $tagged.core.version, '0.9.4', $after.core.version
		$versions | Sort-Object { [semver]$_ } | Should -Be $versions
	}
	It 'ranks dev assets above published ones that core already requires' {
		# The assets of the next release are public, but its core is not
		$plan = Get-TestDevPlan @{ PublishedAssets = '0.1.5'; Changed = @{ Core = $false; Assets = $true }
			Info = @{ Core = '0.9.4'; Assets = '0.1.5'; RequiredAssets = '0.1.5' } }
		Test-Satisfies $plan.assets.version '0.1.5' | Should -BeTrue
	}
	It 'builds a zip again that is gone from the release' {
		$state = New-State
		$plan = Get-TestDevPlan @{ State = $state; Release = New-TestRelease 'dev-latest' $false (New-Zip $state.core.zip); Changed = @{ Core = $false; Assets = $false } }
		$plan.action | Should -Be 'build'
		$plan.core.build | Should -BeFalse
		$plan.assets.version | Should -Be '0.1.5-dev.3+bbbbbbb'
	}
	It 'cleans up leftover zips or an old tag, for the commit of the state' {
		$state = New-State
		$release = New-StateRelease $state
		$none = @{ Core = $false; Assets = $false }
		$plan = Get-TestDevPlan @{ State = $state; Release = $release; Changed = $none; TagCommit = 'c' * 40 }
		$plan.action | Should -Be 'cleanup'
		$plan.commit | Should -Be $Old
		$release.assets += New-Zip 'mod_reforged_core-0.9.4-dev.27+ccccccc.zip' 3
		(Get-TestDevPlan @{ State = $state; Release = $release; Changed = $none }).action | Should -Be 'cleanup'
	}
}

Describe 'Set-DevVersions' {
	BeforeEach {
		$mod = Join-Path $TestDrive ([guid]::NewGuid())
		New-Item -ItemType Directory "$mod/scripts/!mods_preload/mod_reforged_assets" | Out-Null
		$core = "$mod/scripts/!mods_preload/mod_reforged.nut"
		$assets = "$mod/scripts/!mods_preload/mod_reforged_assets/mod_reforged_assets_registration.nut"
		Set-Content -LiteralPath $core "`tVersion = `"0.9.3`",`n`tID = `"mod_reforged`",`n`t`"mod_reforged_assets >= 0.1.4`"`n" -NoNewline
		Set-Content -LiteralPath $assets "`tVersion = `"0.1.4`",`n`tID = `"mod_reforged_assets`",`n`t`"mod_reforged`"`n" -NoNewline
	}
	It 'writes versions and requirements' {
		Set-DevVersions $mod (Get-TestDevPlan @{ Changed = @{ Core = $true; Assets = $true } })
		Get-Content -LiteralPath $core -Raw | Should -BeExactly "`tVersion = `"0.9.4-dev.1+bbbbbbb`",`n`tID = `"mod_reforged`",`n`t`"mod_reforged_assets >= 0.1.5-dev.1`"`n"
		Get-Content -LiteralPath $assets -Raw | Should -BeExactly "`tVersion = `"0.1.5-dev.1+bbbbbbb`",`n`tID = `"mod_reforged_assets`",`n`t`"mod_reforged >= 0.9.4-dev.1`"`n"
	}
	It 'keeps the requirement of published assets' {
		Set-DevVersions $mod (Get-TestDevPlan)
		Get-Content -LiteralPath $core -Raw | Should -BeLike '*mod_reforged_assets >= 0.1.4"*'
		Get-Content -LiteralPath $assets -Raw | Should -BeLike '*Version = "0.1.4"*'
	}
}

Describe 'Publishing' {
	BeforeEach {
		$global:TestCalls = [Collections.Generic.List[string]]::new()
		$global:TestReleases = @()
		Mock -ModuleName release-tools Invoke-GitHubApi {
			if ($Body -and $Body.body) { $global:TestBody = $Body.body }
			$global:TestCalls.Add("$Method $Path$(if ($Body -and $Body.ContainsKey('draft')) { " draft=$($Body.draft)" })")
			if ($Method -eq 'GET' -and $Path -like '*/releases?*') { return $global:TestReleases }
			if ($Method -eq 'GET' -and $Path -match '/releases/\d+$') { return $global:TestReleases[0] }
			if ($Method -eq 'GET') { return }
			# Like GitHub, which changes the tag of a draft if an edit doesn't name it
			return [pscustomobject]@{ id = 7; assets = @(); tag_name = $Body.tag_name ?? 'untagged-1' }
		}
		Mock -ModuleName release-tools Send-ReleaseZip { $global:TestCalls.Add("UPLOAD $Repo $(Split-Path $Path -Leaf)") }
	}
	AfterAll { Remove-Variable TestCalls, TestReleases, TestBody -Scope Global -ErrorAction Ignore }

	Context 'Dev build' {
		BeforeEach {
			$state = New-State
			$global:TestReleases = @(New-StateRelease $state)
			$plan = Get-TestDevPlan @{ State = $state; Release = $global:TestReleases[0] }
			$plan.seen = Get-PageBuild $global:TestReleases[0]
			$notes = New-PageNotes -Fixes '- New one'
		}
		It 'uploads, then edits the text, then deletes the old zip and moves the tag' {
			Publish-DevRelease -Repo o/r -Plan $plan -NewNotes $notes -ZipFolder zips
			$global:TestCalls | Where-Object { $_ -notlike 'GET*' } | Should -Be @(
				'UPLOAD o/r mod_reforged_core-0.9.4-dev.29+bbbbbbb.zip'
				'PATCH repos/o/r/releases/7 draft=False'
				'DELETE repos/o/r/releases/assets/1'
				'POST repos/o/r/git/refs'
			)
		}
		It 'keeps edits that were made during the run' {
			Mock -ModuleName release-tools Send-ReleaseZip { $global:TestReleases[0].body = $global:TestReleases[0].body.Replace('Edited by hand', 'Edited again') }
			Publish-DevRelease -Repo o/r -Plan $plan -NewNotes $notes -ZipFolder zips
			(Read-PageNotes $global:TestBody).FIXES | Should -Be "- Edited again`n- New one"
		}
		It 'does not add the notes twice if the job is started again' {
			$global:TestReleases[0].body = Format-DevPage $plan $notes (New-PageNotes)
			Publish-DevRelease -Repo o/r -Plan $plan -NewNotes $notes -ZipFolder zips
			$global:TestCalls | Where-Object { $_ -like 'PATCH*' -or $_ -like 'UPLOAD*' } | Should -BeNullOrEmpty
			$global:TestCalls | Should -Contain 'POST repos/o/r/git/refs'
		}
		It 'stops a <action> if another build was published in the meantime' -ForEach @(
			@{ action = 'build' }, @{ action = 'cleanup' }, @{ action = 'delete' }
		) {
			$plan.action = $action
			$state.commit = 'c' * 40
			foreach ($stable in '0.9.3', '0.9.4') {
				$state.stable = $stable
				foreach ($continues in $true, $false) {
					$plan.continues = $continues
					$global:TestReleases = @(New-StateRelease $state)
					{ Publish-DevRelease -Repo o/r -Plan $plan -NewNotes $notes -ZipFolder zips } | Should -Throw '*changed since*'
				}
			}
			$global:TestCalls | Where-Object { $_ -notlike 'GET*' } | Should -BeNullOrEmpty
		}
		It 'stops before creating a draft if the release it continues is gone' {
			foreach ($seen in $plan.seen, 'release without a state') {
				$plan.seen = $seen
				$global:TestReleases = @()
				{ Publish-DevRelease -Repo o/r -Plan $plan -NewNotes $notes -ZipFolder zips } | Should -Throw '*changed since*'
			}
			$global:TestCalls | Where-Object { $_ -notlike 'GET*' } | Should -BeNullOrEmpty
		}
		It 'does not delete a release that was not there before' {
			$plan.action = 'delete'
			$plan.seen = 'no release'
			$global:TestReleases = @(New-TestRelease 'dev-latest' $true)
			{ Publish-DevRelease -Repo o/r -Plan $plan -ZipFolder zips } | Should -Throw '*changed since*'
		}
		It 'fails if the state on the page is damaged' {
			$global:TestReleases[0].body = $global:TestReleases[0].body.Replace('v1 ', 'v1 !')
			{ Publish-DevRelease -Repo o/r -Plan $plan -NewNotes $notes -ZipFolder zips } | Should -Throw '*damaged*'
		}
		It 'continues with the draft of its own failed upload' {
			$plan = Get-TestDevPlan
			$plan.seen = 'no release'
			$global:TestReleases = @(New-TestRelease 'dev-latest' $true)
			Publish-DevRelease -Repo o/r -Plan $plan -NewNotes $notes -ZipFolder zips
			$global:TestCalls | Should -Not -Contain 'POST repos/o/r/releases draft=True'
			$global:TestCalls | Should -Contain 'PATCH repos/o/r/releases/7 draft=False'
		}
		It 'deletes the tag if its release is already gone' {
			Mock -ModuleName release-tools Find-Tag { $true }
			$plan.action = 'delete'
			$global:TestReleases = @()
			Publish-DevRelease -Repo o/r -Plan $plan -ZipFolder zips
			$global:TestCalls | Where-Object { $_ -notlike 'GET*' } | Should -Be 'DELETE repos/o/r/git/refs/tags/dev-latest'
		}
		It 'changes nothing else if an upload fails, so the next run builds again' {
			Mock -ModuleName release-tools Send-ReleaseZip { throw 'connection lost' }
			{ Publish-DevRelease -Repo o/r -Plan $plan -NewNotes $notes -ZipFolder zips } | Should -Throw 'connection lost'
			$global:TestCalls | Where-Object { $_ -notlike 'GET*' } | Should -BeNullOrEmpty
		}
		It 'keeps test releases as drafts' {
			$plan = Get-TestDevPlan @{ Tag = 'dev-test' }
			$plan.seen = 'no release'
			$global:TestReleases = @()
			{ Publish-DevRelease -Repo o/r -Plan $plan -NewNotes $notes -ZipFolder zips -FailAt 'after text edit' } | Should -Throw 'Failed on purpose*'
			$global:TestCalls | Where-Object { $_ -like '*draft=*' } | Should -Be 'POST repos/o/r/releases draft=True', 'PATCH repos/o/r/releases/7 draft=True'
		}
		It 'never fails on purpose for the public release' {
			{ Publish-DevRelease -Repo o/r -Plan $plan -NewNotes $notes -ZipFolder zips -FailAt 'before text edit' } | Should -Throw '*not possible*'
			$global:TestCalls | Should -BeNullOrEmpty
		}
	}

	Context 'Stable drafts' {
		BeforeEach {
			$plan = @{ tag = '0.9.4'; core = @{ zip = 'mod_reforged_core-0.9.4.zip' }; assets = @{ build = $true; version = '0.1.5'; zip = 'mod_reforged_assets-0.1.5.zip' } }
		}
		It 'creates the assets first and the core last' {
			Publish-StableDrafts -Repo o/r -AssetsRepo o/a -AssetsToken t -Plan $plan -Body text -ZipFolder zips
			$global:TestCalls | Where-Object { $_ -notlike 'GET*' } | Should -Be @(
				'POST repos/o/a/releases draft=True'
				'UPLOAD o/a mod_reforged_assets-0.1.5.zip'
				'POST repos/o/r/releases draft=True'
				'UPLOAD o/r mod_reforged_core-0.9.4.zip'
			)
		}
		It 'continues with the draft of a failed run' {
			$global:TestReleases = @(New-TestRelease '0.1.5' $true)
			Publish-StableDrafts -Repo o/r -AssetsRepo o/a -AssetsToken t -Plan $plan -Body text -ZipFolder zips
			$global:TestCalls | Should -Contain 'PATCH repos/o/a/releases/7 draft=True'
		}
		It 'never touches a published release' {
			$global:TestReleases = @(New-TestRelease '0.1.5' $false)
			{ Publish-StableDrafts -Repo o/r -AssetsRepo o/a -AssetsToken t -Plan $plan -Body text -ZipFolder zips } | Should -Throw '*already released*'
			$global:TestCalls | Where-Object { $_ -notlike 'GET*' } | Should -BeNullOrEmpty
		}
	}

	Context 'Required assets' {
		BeforeEach {
			Mock -ModuleName release-tools Invoke-GitHubApi {
				return [pscustomobject]@{ content = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes("`t`"mod_reforged_assets >= 0.1.5`"`n")) }
			} -ParameterFilter { $Path -like '*/contents/*' }
			$published = New-TestRelease '0.1.4' $false (New-Zip 'mod_reforged_assets-0.1.4.zip') -Id 4
			$draft = New-TestRelease '0.1.5' $true (New-Zip 'mod_reforged_assets-0.1.5.zip') -Id 5
			$options = @{ Repo = 'o/r'; CoreTag = '0.9.4'; AssetsRepo = 'o/a'; AssetsToken = 't' }
		}
		It 'publishes nothing if they are public' {
			$global:TestReleases = @((New-TestRelease '0.1.5' $false), $published)
			Publish-RequiredAssets @options | Should -Be '0.1.5'
			$global:TestCalls | Where-Object { $_ -like 'PATCH*' } | Should -BeNullOrEmpty
		}
		It 'publishes the draft' {
			$global:TestReleases = @($draft, $published)
			Publish-RequiredAssets @options | Should -Be '0.1.5'
			$global:TestCalls | Should -Contain 'PATCH repos/o/a/releases/5 draft=False'
		}
		It 'only says so in a dry run' {
			$global:TestReleases = @($draft, $published)
			Publish-RequiredAssets @options -DryRun | Should -Be '0.1.4'
			$global:TestCalls | Where-Object { $_ -like 'PATCH*' } | Should -BeNullOrEmpty
		}
		It 'fails without exactly one draft that has a zip' {
			$global:TestReleases = @($published)
			{ Publish-RequiredAssets @options } | Should -Throw '*neither a release nor a draft*'
			$global:TestReleases = @($draft, $draft, $published)
			{ Publish-RequiredAssets @options } | Should -Throw '*2 releases or drafts*'
			$global:TestReleases = @((New-TestRelease '0.1.5' $true), $published)
			{ Publish-RequiredAssets @options } | Should -Throw '*exactly one assets zip*'
			$global:TestCalls | Where-Object { $_ -like 'PATCH*' } | Should -BeNullOrEmpty
		}
	}
}

Describe 'Required mods' {
	BeforeAll {
		Mock -ModuleName release-tools Get-Releases {
			$beta = New-TestRelease '1.10.0-beta.1' $false
			$beta.prerelease = $true
			if ($Repo -eq 'MSUTeam/MSU') { return (New-TestRelease '1.9.0' $false), $beta, (New-TestRelease '1.8.0' $false), (New-TestRelease '2.0.0' $true) }
		}
	}
	It 'reads the list, also without commas and with comments' {
		$text = "local requiredMods = [`n`t`"vanilla >= 1.5.2-2`",`n`t`"mod_msu >= 1.9.0`"`n`t// `"mod_old`" [1.0],`n`t`"mod_upd`", `"mod_x`"`n];`nlocal other = [`"x`"];"
		Read-RequiredMods $text | Should -Be 'vanilla >= 1.5.2-2', 'mod_msu >= 1.9.0', 'mod_upd', 'mod_x'
	}
	It 'reads entries with a name and a note' {
		$text = "local requiredMods = [`n`t`"mod_msu >= 1.9.0 (MSU) [See https://example.com]`", /* `"mod_old`" */`n`t`"mod_upd [Note]`"`n];"
		$mods = Read-RequiredMods $text
		$mods | Should -Be 'mod_msu >= 1.9.0 (MSU) [See https://example.com]', 'mod_upd [Note]'
		Get-RequirementProblems $mods[0] | Should -BeNullOrEmpty
		Get-RequirementProblems 'mod_msu >= 2.0.0 [Note]' | Should -BeLike '*is 1.9.0*'
		Get-RequirementProblems $mods[1] | Should -BeLike '*no published version*'
	}
	It 'accepts published versions' {
		Get-RequirementProblems 'mod_msu >= 1.9.0', 'mod_msu >= 1.8.5', 'mod_msu', 'mod_msu >= 1.10.0-beta.1' | Should -BeNullOrEmpty
	}
	It 'skips the game and the assets' {
		Get-RequirementProblems 'vanilla >= 1.5.2-2', 'dlc_unhold', 'mod_reforged_assets >= 9.9.9' | Should -BeNullOrEmpty
	}
	It 'reports versions that are drafts, prereleases or missing' {
		Get-RequirementProblems 'mod_msu >= 2.0.0' | Should -BeLike '*newest published version in MSUTeam/MSU is 1.9.0*'
		Get-RequirementProblems 'mod_msu >= 1.10.0' | Should -BeLike '*is 1.9.0*'
		Get-RequirementProblems 'mod_upd' | Should -BeLike '*no published version*'
	}
	It 'reports what it cannot check' {
		Get-RequirementProblems 'mod_unknown' | Should -BeLike '*RequiredModRepos*'
		Get-RequirementProblems 'mod_msu == 1.9.0' | Should -BeLike "*can't read*"
		Get-RequirementProblems 'mod_msu >= new' | Should -BeLike "*can't read*"
	}
}

Describe 'Stable plan' {
	BeforeAll {
		function Get-TestStablePlan([hashtable]$Changes = @{}) {
			$options = @{
				Tag = '0.9.4'; Commit = $New; Stable = '0.9.3'; PublishedAssets = '0.1.4', '0.1.3'
				Info = @{ Core = '0.9.4'; Assets = '0.1.5'; RequiredAssets = '0.1.5' }; Changed = @{ Core = $true; Assets = $true }
			}
			foreach ($key in $Changes.Keys) { $options[$key] = $Changes[$key] }
			return New-StablePlan @options
		}
	}
	It 'builds both parts' {
		$plan = Get-TestStablePlan
		$plan.action | Should -Be 'build'
		$plan.assets.zip | Should -Be 'mod_reforged_assets-0.1.5.zip'
	}
	It 'leaves out unchanged assets that are published' {
		$plan = Get-TestStablePlan @{ Info = @{ Core = '0.9.4'; Assets = '0.1.4'; RequiredAssets = '0.1.4' }; Changed = @{ Core = $true; Assets = $false } }
		$plan.assets.build | Should -BeFalse
	}
	It 'builds unchanged assets that were never published' {
		(Get-TestStablePlan @{ Changed = @{ Core = $true; Assets = $false } }).assets.build | Should -BeTrue
	}
	It 'fails for wrong versions' {
		{ Get-TestStablePlan @{ Tag = '0.9.5' } } | Should -Throw '*The tag is 0.9.5*'
		{ Get-TestStablePlan @{ Info = @{ Core = '0.9.4'; Assets = '0.1.5'; RequiredAssets = '0.1.4' } } } | Should -Throw '*Core requires*'
		{ Get-TestStablePlan @{ PublishedAssets = '0.1.5', '0.1.4' } } | Should -Throw '*already released*'
	}
	It 'fails for required mods that are not published' {
		{ Get-TestStablePlan @{ RequirementProblems = 'Core requires mod_msu' } } | Should -Throw '*Core requires mod_msu*'
	}
	It 'only warns in a test run' {
		(Get-TestStablePlan @{ Tag = ''; PublishedAssets = '0.1.5'; RequirementProblems = 'Core requires mod_msu' } 3>$null).action | Should -Be 'build'
	}
	It 'skips a finished draft or a release, but not a draft without a zip' {
		(Get-TestStablePlan @{ Release = New-TestRelease '0.9.4' $false }).action | Should -Be 'none'
		(Get-TestStablePlan @{ Release = New-TestRelease '0.9.4' $true (New-Zip 'mod_reforged_core-0.9.4.zip') }).action | Should -Be 'none'
		(Get-TestStablePlan @{ Release = New-TestRelease '0.9.4' $true }).action | Should -Be 'build'
	}
}

Describe 'Discord message' {
	It 'removes references and shortens long notes at a line' {
		$notes = "- One (#12)`n- Two [abc1234]`n" + ("- Filler line`n" * 400)
		$text = (New-DiscordMessage -Role 1 -Title t -Url https://example.com -Intro "Intro`n" -Notes $notes).embeds[0].description
		$text | Should -BeLike "Intro`n`n---`n- One`n- Two`n- Filler*"
		$text | Should -Not -Match '#12|abc1234'
		$text.Length | Should -BeLessThan 4096
		$text.EndsWith("- Filler line`n... [Read More](https://example.com)`n---") | Should -BeTrue
	}
}
