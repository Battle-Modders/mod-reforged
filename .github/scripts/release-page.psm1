# The text of a release.
#
# The notes on the page of the dev release are the only copy, and they are edited there by hand: anything may be
# reworded, deleted, merged, moved or added. Each build moves them from "New Changes" to "Earlier Changes" as they are,
# and the stable release takes them over. So text on the page is never written again, shortened or dropped.
# If it can't be read completely, that is an error.
#
# Notes are a table with the text of each section, and "ai": whether an AI wrote some of it.
$ErrorActionPreference = 'Stop'

$Sections = 'FEATURES', 'FIXES', 'OTHER'
$MaxLength = 124000 # GitHub allows 125,000 characters
$AiNotice = '*Some or all of these notes were generated with the help of AI.*'
$NoNotes = '*None*'

# ---------- Notes ----------

function New-PageNotes([string]$Features, [string]$Fixes, [string]$Other, [bool]$Ai) {
	return [ordered]@{ FEATURES = $Features; FIXES = $Fixes; OTHER = $Other; ai = $Ai }
}

function Join-PageNotes($First, $Second) {
	$joined = New-PageNotes -Ai ($First.ai -or $Second.ai)
	foreach ($section in $Sections) {
		$joined[$section] = (@($First[$section], $Second[$section]) | Where-Object { $_ }) -join "`n"
	}
	return $joined
}

# The notes on the page of the dev release, the earlier ones first
function Read-PageNotes([string]$Page) {
	$parts = @{ New = New-PageNotes; Earlier = New-PageNotes }
	$text = $Page -replace '\r\n', "`n" -replace '<!-- reforged-dev-state .*?-->'
	$part = $null; $section = $null; $found = @(); $lines = @{}
	foreach ($line in $text -split "`n") {
		if ($line -match '^##?\s+(.*)$') {
			$title = $Matches[1]
			$part = switch -Regex ($title) {
				'^New Changes\b' { 'New' }
				'^Earlier Changes\b' { 'Earlier' }
				'^(Total Changes|All Project Changes)\b' { 'Total' } # until 2026-12 this list also repeated the new changes
				default { throw "The page of the dev release has the unknown heading '$line'." }
			}
			if ($part -in $found) { throw "The page of the dev release has the heading '$line' twice." }
			$found += $part
			$section = $null
		}
		elseif (-not $part) { } # the versions at the top, which are written again
		elseif ($line -match '^###\s+(.*?)\s*$') {
			$section = $Matches[1].ToUpperInvariant()
			if ($section -notin $Sections) { throw "The page of the dev release has the unknown heading '$line'." }
		}
		elseif ($section) {
			if (-not $lines["$part $section"]) { $lines["$part $section"] = [Collections.Generic.List[string]]::new() }
			$lines["$part $section"].Add($line)
		}
		elseif ($line.Trim() -notin '', '---', $NoNotes) {
			throw "The page of the dev release has text outside of FEATURES, FIXES and OTHER: '$line'."
		}
	}
	if (-not $found) { throw 'The page of the dev release has no list of changes.' }
	if ('Total' -in $found -and 'Earlier' -in $found) { throw "The page of the dev release has both 'Total Changes' and 'Earlier Changes'." }

	foreach ($key in $lines.Keys) {
		$from, $name = $key -split ' '
		if ($from -eq 'New' -and 'Total' -in $found) { continue }
		$target = $from -eq 'New' ? $parts.New : $parts.Earlier
		# The line between the two lists ends up in the last section of the first
		$target[$name] = (($lines[$key] -join "`n") -replace '(^|\n)\s*---\s*$' -replace '^\s*\n').TrimEnd()
	}
	$notes = Join-PageNotes $parts.Earlier $parts.New
	$notes.ai = $text.Contains($AiNotice)
	return $notes
}

function Format-PageNotes($Notes) {
	$blocks = foreach ($section in $Sections) {
		if ($Notes[$section]) { "### $section`n$($Notes[$section])" }
	}
	return $blocks -join "`n"
}

function Get-AiNotice($Notes) {
	return $Notes.ai ? $AiNotice : ''
}

# ---------- State of the dev build ----------
# It is stored at the end of the page, as a comment that GitHub doesn't show:
#   commit  what the build was made from
#   stable  the published stable release that the build and its notes are based on
#   core, assets  version and zip (without a zip, players use the one of the published stable release)
# In base64, so nobody changes it by accident.

function ConvertTo-StateComment($State) {
	$json = ConvertTo-Json $State -Depth 5 -Compress
	return "<!-- reforged-dev-state v1 $([Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($json))) -->"
}

# Returns nothing for a page without a state. A state that can't be read is an error: treating it as
# missing would restart the numbers.
function ConvertFrom-StateComment([string]$Page) {
	if ($Page -notmatch 'reforged-dev-state') { return }
	if ($Page -notmatch '<!-- reforged-dev-state v1 (?<data>[A-Za-z0-9+/=]+) -->') { throw 'The state in the dev release is damaged.' }
	try { $state = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($Matches['data'])) | ConvertFrom-Json -AsHashtable }
	catch { throw "The state in the dev release is damaged: $($_.Exception.Message)" }
	foreach ($key in 'commit', 'stable', 'core', 'assets') {
		if (-not $state -or -not $state.ContainsKey($key)) { throw "The state in the dev release has no '$key'." }
	}
	return $state
}

# ---------- Pages ----------

function Format-DevPage($Plan, $NewNotes, $EarlierNotes) {
	$notice = Get-AiNotice (Join-PageNotes $EarlierNotes $NewNotes)
	$new = Format-PageNotes $NewNotes
	$earlier = Format-PageNotes $EarlierNotes
	$lines = @(
		'Automatically generated'
		''
		"Core Version: $($Plan.core.version)$($Plan.core.zip ? '' : " ([stable release]($($Plan.core.url)))")"
		"Assets Version: $($Plan.assets.version)$($Plan.assets.zip ? '' : " ([stable release]($($Plan.assets.url)))")"
		"Commit: $($Plan.commit.Substring(0, 7))"
		''
		if ($notice) { $notice, '' }
		'## New Changes (Since last build)'
		$new ? $new : $NoNotes
		''
		'---'
		"## Earlier Changes (Since $($Plan.stable))"
		$earlier ? $earlier : $NoNotes
		''
		ConvertTo-StateComment ([ordered]@{
			commit = $Plan.commit
			stable = $Plan.stable
			core = [ordered]@{ version = $Plan.core.version; zip = $Plan.core.zip }
			assets = [ordered]@{ version = $Plan.assets.version; zip = $Plan.assets.zip }
		})
	)
	$page = $lines -join "`n"
	if ($page.Length -gt $MaxLength) { throw "The page of the dev release would have $($page.Length) characters, more than GitHub allows. Shorten its notes by hand." }
	return $page
}

# Unreleased: notes of commits that are in the dev build, but not in this release
function Format-StablePage($Notes, [string[]]$Unreleased) {
	$main = foreach ($section in 'FEATURES', 'FIXES') {
		if ($Notes[$section]) { "### $section`n$($Notes[$section])" }
	}
	$other = if ($Notes.OTHER) { "### OTHER`n$($Notes.OTHER)" }
	$page = (@(($main -join "`n`n"), $other) | Where-Object { $_ }) -join "`n`n---`n"
	if ($Unreleased) {
		$page = "> [!WARNING]`n> The last dev build was newer than this release. Remove the notes of these changes, and then this warning:`n" +
			(($Unreleased | ForEach-Object { "> $_" }) -join "`n") + "`n`n$page"
	}
	return $page
}

Export-ModuleMember -Function *-*
