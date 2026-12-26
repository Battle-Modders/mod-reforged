# What each of the two mod zips contains. The build and the change detection both use these lists.
# Paths are relative to the repo root.
$AssetsRegistration = 'scripts/!mods_preload/mod_reforged_assets' # inside a core folder, but ships in assets
$CoreFolders = 'mod_reforged', 'mod_reforged_AfterHooks', 'preload', 'scripts', 'ui'
$AssetsFolders = 'brushes', 'gfx', 'music', 'sounds', 'unpacked_brushes'
# In neither zip, and never trigger a build. The same goes for dot folders and files in the repo root.
$DevFolders = @('tests')

function Test-InFolder($path, $folders) {
	foreach ($folder in $folders) {
		if ($path.StartsWith("$folder/", [StringComparison]::Ordinal)) { return $true }
	}
	return $false
}

# Which zips the given changed files (paths as printed by git) belong to
function Get-ChangedParts([string[]]$Files) {
	$core = $false
	$assets = $false
	foreach ($file in $Files) {
		if (-not $file) { continue }
		if (Test-InFolder $file (@($AssetsFolders) + $AssetsRegistration)) { $assets = $true }
		elseif (Test-InFolder $file $CoreFolders) { $core = $true }
	}
	return @{ Core = $core; Assets = $assets }
}

# Files changed between two commits, in the current git repo
function Get-ChangedFiles([string]$From, [string]$To) {
	# Without quotepath=off git quotes and escapes non-ASCII paths. Without --no-renames a file moved
	# from one zip to the other would only be listed at its new path.
	$files = git -c core.quotepath=off diff --name-only --no-renames $From $To
	if ($LASTEXITCODE) { throw "Could not compare $From with $To." }
	return $files
}

# The BBBuilder arguments that select the files of one zip
function Get-ZipArguments([string]$ModPath, [ValidateSet('Core', 'Assets')][string]$Part) {
	$folders = @(Get-ChildItem -LiteralPath $ModPath -Directory -Force | ForEach-Object Name)
	$dotFolders = @($folders | Where-Object { $_.StartsWith('.') })
	$unknown = @($folders | Where-Object { $_ -notin ($dotFolders + $CoreFolders + $AssetsFolders + $DevFolders) })
	if ($unknown) { throw "Unknown folder: $($unknown -join ', '). Add it to a list in .github/actions/build-mod/ModParts.psm1." }

	$excluded = $dotFolders + $DevFolders
	if ($Part -eq 'Core') {
		return '-excludedfolders', (($excluded + $AssetsFolders + $AssetsRegistration) -join ',')
	}
	return '-excludedfolders', (($excluded + $CoreFolders) -join ','), '-includedfolders', $AssetsRegistration
}

# The newest stable version tag (x.y.z), or nothing if there is none.
# With -MergedInto only tags in that commit's history count.
function Get-LatestStableTag([string]$MergedInto) {
	$options = @()
	if ($MergedInto) { $options += '--merged', $MergedInto }
	$tags = git tag --sort=-version:refname @options
	if ($LASTEXITCODE) { throw 'Could not list the tags.' }
	return $tags | Where-Object { $_ -match '^\d+\.\d+\.\d+$' } | Select-Object -First 1
}

Export-ModuleMember -Function Get-ChangedParts, Get-ChangedFiles, Get-ZipArguments, Get-LatestStableTag
