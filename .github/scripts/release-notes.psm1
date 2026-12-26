# Writes the release notes of commits
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8 # how the output of git is read; only Windows has another default

Import-Module (Join-Path $PSScriptRoot 'release-tools.psm1'), (Join-Path $PSScriptRoot 'release-page.psm1')

# ---------- Commits ----------

# The commits that get a note, oldest first
function Get-NoteCommits([string]$From, [string]$To) {
	$log = (git log "$From..$To" --reverse '--pretty=format:%H|%B%x1F') -join "`n"
	if ($LASTEXITCODE) { throw "Could not list the commits from $From to $To." }
	foreach ($commit in $log -split [char]31) {
		if ($commit.Trim() -notmatch '(?s)^(?<sha>[0-9a-f]{40})\|(?<message>.*)') { continue }
		$sha = $Matches['sha']
		$header, $body = $Matches['message'].Trim() -split '\r?\n', 2
		$header = "$header".Trim()
		if (-not $header) { continue }
		if ($header -match '^(chore|docs|style|ci)(\([^)]+\))?!?:') { continue }
		if ($header -match '^Merge (pull request|branch|remote-tracking branch)') { continue }

		$section = 'OTHER'; $prefix = ''; $subject = $header
		if ($header -match '^(?<type>feat|fix)(\((?<scope>[^)]+)\))?!?: (?<subject>.+)$') {
			$section = $Matches['type'] -eq 'feat' ? 'FEATURES' : 'FIXES'
			$subject = $Matches['subject'].Trim()
			if ($Matches['scope'] -eq 'vanilla') { $prefix = 'Vanilla Fix: ' }
		}
		[ordered]@{
			sha = $sha
			section = $section
			prefix = $prefix
			header = $subject -replace '\s*\(#\d+\)$'
			body = ("$body" -replace '(?m)^\s*(Co-authored-by|Signed-off-by):.*$' -replace '(?m)^-{3,}\s*$' -replace '(\r?\n\s*){3,}', "`n`n").Trim()
			pr = $header -match '\(#(\d+)\)$' ? $Matches[1] : ''
		}
	}
}

function Get-NoteRef([string]$Repo, $Commit) {
	$number = $Commit.pr
	if (-not $number) {
		try {
			$number = Invoke-GitHubApi GET "repos/$Repo/commits/$($Commit.sha)/pulls" |
				Where-Object { $_.merged_at -and $_.base.repo.full_name -eq $Repo } | Select-Object -First 1 -ExpandProperty number
		}
		catch { Write-Warning "Could not look up the PR of $($Commit.sha), using the commit instead. $($_.Exception.Message)" }
	}
	return $number ? "(#$number)" : "[$($Commit.sha.Substring(0, 7))]"
}

# The code change, as context for the AI. Diff headers are left out, so the AI sees no hashes
# or line counts that it could mistake for references.
function Get-NoteDiff([string]$Sha) {
	$lines = git show $Sha -p --format= -- . ':(exclude).github' ':(exclude)brushes' ':(exclude)gfx' ':(exclude)music' ':(exclude)sounds' ':(exclude)unpacked_brushes'
	if ($LASTEXITCODE) { throw "Could not show $Sha." }
	$clean = foreach ($line in $lines) {
		if ($line -match '^diff --git a/(.+?) b/') { "File: $($Matches[1])" }
		elseif ($line -notmatch '^(index |--- (a/|/dev/null)|\+\+\+ (b/|/dev/null)|@@|new file mode|deleted file mode|old mode|new mode|similarity index|rename from|rename to|Binary files)') { $line }
	}
	$diff = ($clean -join "`n").Trim()
	if ($diff.Length -gt 2500) { $diff = $diff.Substring(0, 2500) + "`n... [Diff Truncated]" }
	return $diff
}

# ---------- AI ----------

$OutputRules = @'
OUTPUT RULES (enforced by the release script):
- Return a JSON array with exactly one object per input item: {"id": "<the item's id>", "text": "<one sentence>", "details": ["<optional sub-point>", ...]}.
- Use only ids from the input. Never add, merge, split or invent items.
- Plain text only: no markdown, bullet characters, headers, commit hashes, PR numbers or bracketed references. These are added automatically.
- Do not add a "Vanilla Fix" prefix. It is added automatically.
- The `diff` field is context only. Never describe changes that are not supported by the item's own header, body or diff.
'@

# One line of plain text, without anything that looks like a reference: (#123), [abc1234], [10 ++--], bare SHAs
function Get-CleanText($Text) {
	$clean = (("$Text" -split '\r?\n').Trim() | Where-Object { $_ }) -join ' '
	$clean = $clean -creplace '^([-*]|#+)\s+' -creplace '^Vanilla Fix:?\s*' -creplace '\s*\(#\d+\)' -creplace '\s*\[[0-9a-fA-F+\-\s]*\]'
	$clean = $clean -creplace '\s*\b(?=[0-9a-f]*[0-9])(?=[0-9a-f]*[a-f])[0-9a-f]{7,40}\b' -creplace '<!--|-->'
	return ($clean -creplace '\s{2,}', ' ').Trim()
}

# The usable entries of an AI response, by item id
function ConvertFrom-AiResponse([string]$Json, [string[]]$Ids) {
	$texts = @{}
	foreach ($entry in @($Json | ConvertFrom-Json)) {
		$id = [string]$entry.id
		if ($id -cnotin $Ids) { Write-Warning "The AI returned the unknown id '$id', dropped: $($entry.text)"; continue }
		if ($texts.ContainsKey($id)) { Write-Warning "The AI returned the id '$id' twice, dropped: $($entry.text)"; continue }
		$text = Get-CleanText $entry.text
		if (-not $text) { continue }
		$texts[$id] = @{ text = $text; details = @($entry.details | ForEach-Object { Get-CleanText $_ } | Where-Object { $_ } | Select-Object -First 5) }
	}
	if (-not $texts.Count) { throw 'The response has no usable entries.' }
	return $texts
}

# Sends a request to a model. Tries again after temporary errors, mostly 503 while the model is overloaded.
# Not after 429: a used-up quota doesn't come back that fast, and the next model has its own.
# -MaximumRetryCount isn't used because it also repeats requests that can't succeed, like one with an unknown model.
function Send-AiRequest([string]$Model, [string]$ApiKey, [string]$Request) {
	$waits = 5, 15 # seconds
	for ($try = 0; ; $try++) {
		try {
			return Invoke-RestMethod -Method POST -Uri "https://generativelanguage.googleapis.com/v1beta/models/${Model}:generateContent" `
				-Headers @{ 'x-goog-api-key' = $ApiKey } -Body ([Text.Encoding]::UTF8.GetBytes($Request)) -ContentType 'application/json; charset=utf-8' -TimeoutSec 300
		}
		catch {
			$status = [int]$_.Exception.Response.StatusCode # 0 without a response, for example after a timeout
			if ($try -ge $waits.Count -or -not ($status -eq 408 -or $status -ge 500)) { throw }
			Write-Host "$Model returned the error $status, trying again in $($waits[$try]) seconds"
			Start-Sleep -Seconds $waits[$try]
		}
	}
}

# Asks one model after the other. Returns nothing if all of them fail.
function Invoke-Ai($Items, [string]$ApiKey, [string]$Instructions, [string[]]$Models) {
	$request = ConvertTo-Json -Depth 20 @{
		systemInstruction = @{ parts = @(@{ text = "$Instructions`n`n$OutputRules" }) }
		contents = @(@{ role = 'user'; parts = @(@{ text = (ConvertTo-Json -InputObject @($Items) -Depth 5) }) })
		generationConfig = @{
			temperature = 0.2
			responseMimeType = 'application/json'
			responseSchema = @{
				type = 'ARRAY'
				items = @{
					type = 'OBJECT'
					properties = @{
						id = @{ type = 'STRING' }
						text = @{ type = 'STRING' }
						details = @{ type = 'ARRAY'; items = @{ type = 'STRING' } }
					}
					required = @('id', 'text')
				}
			}
		}
	}
	foreach ($model in $Models) {
		try {
			Write-Host "Asking $model about $(@($Items).Count) changes"
			$response = Send-AiRequest $model $ApiKey $request
			$text = (@($response.candidates[0].content.parts) | Where-Object { -not $_.thought } | ForEach-Object text) -join ''
			return ConvertFrom-AiResponse $text @($Items | ForEach-Object { $_.id })
		}
		catch { Write-Warning "$model failed: $($_.Exception.Message)" }
	}
	Write-Warning 'All models failed, using the commit titles.'
}

# ---------- Notes ----------

# Notes for the given commits. Without UseAi, or where the AI fails, they are the commit titles.
function New-Notes {
	param([string]$Repo, $Commits, [switch]$UseAi, [switch]$IncludeDiffs, [string]$ApiKey, [string]$Instructions, [string[]]$Models)
	$lines = @{ FEATURES = @(); FIXES = @(); OTHER = @() }
	$usedAi = $false
	$askAi = $UseAi -and $ApiKey
	if ($UseAi -and -not $ApiKey) { Write-Warning 'There is no API key for the AI, using the commit titles.' }
	$batchSize = 25 # after a long break there can be too many for one request
	$commitList = @($Commits)
	for ($start = 0; $start -lt $commitList.Count; $start += $batchSize) {
		$batch = @($commitList | Select-Object -Skip $start -First $batchSize)
		$texts = @{}
		if ($askAi) {
			$n = 0
			$items = foreach ($commit in $batch) {
				$n++
				[ordered]@{ id = "c$n"; section = $commit.section; header = $commit.header; body = $commit.body; diff = $IncludeDiffs ? (Get-NoteDiff $commit.sha) : '' }
			}
			$answer = Invoke-Ai $items $ApiKey $Instructions $Models
			if ($answer) { $texts = $answer }
		}
		$n = 0
		foreach ($commit in $batch) {
			$n++
			$written = $texts["c$n"]
			$text = $written ? $written.text : $commit.header
			$lines[$commit.section] += "- $($commit.prefix)$text $(Get-NoteRef $Repo $commit)"
			if ($written) {
				$usedAi = $true
				$lines[$commit.section] += @($written.details | ForEach-Object { "    - $_" })
			}
			elseif (-not $UseAi -and $commit.body) {
				$lines[$commit.section] += @($commit.body -split '\r?\n' | ForEach-Object { "  $_".TrimEnd() })
			}
		}
	}
	return New-PageNotes -Features ($lines.FEATURES -join "`n") -Fixes ($lines.FIXES -join "`n") -Other ($lines.OTHER -join "`n") -Ai $usedAi
}

# The announcement of a new dev build
function New-DevMessage([string]$Repo, $Plan, $NewNotes) {
	$notes = (@((Get-AiNotice $NewNotes), (Format-PageNotes $NewNotes)) | Where-Object { $_ }) -join "`n"
	$links = foreach ($part in 'core', 'assets') {
		$name = $part -eq 'core' ? 'Core' : 'Assets'
		"- 🔗 **[$name ($($Plan[$part].build ? 'New' : 'Same as last build'))]($($Plan[$part].url))**"
	}
	return New-DiscordMessage -Role '1503510049589563622' -Title '🚀 New Reforged Development Build' `
		-Url "https://github.com/$Repo/releases/tag/$($Plan.tag)" -Notes $notes `
		-CoreVersion $Plan.core.version -AssetsVersion $Plan.assets.version -Footer 'Reforged Automated Dev-Build System' `
		-Intro ("A new rolling development build has been created.`nDevelopment builds may be unstable.`n### 📥 Downloads`n" +
			($links -join "`n") + "`nThese links are only valid until the respective file gets a new version.")
}

# The announcement of a new stable release, once it is on Nexus
function New-ReleaseMessage {
	param([string]$Url, [string]$Notes, [string]$CoreVersion, [string]$CoreUrl, [bool]$CoreIsNew, [string]$AssetsVersion, [string]$AssetsUrl, [bool]$AssetsAreNew)
	return New-DiscordMessage -Role '1503510173606608896' -Title "Release $CoreVersion" -Url $Url -Notes $Notes `
		-CoreVersion $CoreVersion -AssetsVersion $AssetsVersion -Footer 'Reforged Release Notification System' `
		-Intro ("A new Reforged version has been released!`n### Downloads (GitHub)`n" +
			"- 🔗 **[Core ($($CoreIsNew ? 'New' : 'Unchanged'))]($CoreUrl)**`n" +
			"- 🔗 **[Assets ($($AssetsAreNew ? 'New' : 'Unchanged'))]($AssetsUrl)**`n" +
			"- 🔗 **[NexusMods](https://www.nexusmods.com/battlebrothers/mods/765?tab=files)**`n")
}

Export-ModuleMember -Function *-*
