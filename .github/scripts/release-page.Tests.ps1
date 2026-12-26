# Run with: Invoke-Pester .github/scripts (needs Pester 5 or newer)
BeforeAll {
	Import-Module "$PSScriptRoot/release-page.psm1" -Force

	$plan = @{
		commit = 'b' * 40; stable = '0.9.3'
		core = @{ version = '0.9.4-dev.2+bbbbbbb'; zip = 'core.zip'; url = 'https://example.com/core' }
		assets = @{ version = '0.1.4'; zip = $null; url = 'https://example.com/assets' }
	}
}

Describe 'Page of the dev release' {
	It 'lists each note once and stores the state' {
		$page = Format-DevPage $plan (New-PageNotes -Fixes '- New fix (#2)' -Ai $true) (New-PageNotes -Features '- Old feature (#1)')
		$page | Should -BeLike "*generated with the help of AI*## New Changes (Since last build)`n### FIXES`n- New fix (#2)`n`n---`n## Earlier Changes (Since 0.9.3)`n### FEATURES`n- Old feature (#1)`n`n<!-- *"
		$page | Should -BeLike '*Assets Version: 0.1.4 (`[stable release`](https://example.com/assets))*'
		$state = ConvertFrom-StateComment $page
		$state.commit | Should -Be $plan.commit
		$state.assets.zip | Should -BeNullOrEmpty
	}
	It 'keeps all notes and edits over several builds' {
		$page = Format-DevPage $plan (New-PageNotes -Features '- One (#1)' -Fixes "- Two (#2)`n    - Detail" -Ai $true) (New-PageNotes)
		# Edited on GitHub, which saves other line ends: reworded, added without a reference, a blank line, a smaller heading
		$page = $page.Replace('- One (#1)', "- Eins «ä» --> 🚀`n`n#### Extra`n- Added by hand").Replace("`n", "`r`n")
		$page = Format-DevPage $plan (New-PageNotes -Fixes '- Three (#3)') (Read-PageNotes $page)
		$page = $page.Replace('- Three (#3)', '- Three, edited')
		$notes = Read-PageNotes (Format-DevPage $plan (New-PageNotes) (Read-PageNotes $page))
		$notes.FEATURES | Should -BeExactly "- Eins «ä» --> 🚀`n`n#### Extra`n- Added by hand"
		$notes.FIXES | Should -BeExactly "- Two (#2)`n    - Detail`n- Three, edited"
		$notes.OTHER | Should -BeNullOrEmpty
		$notes.ai | Should -BeTrue
	}
	It 'does not bring back deleted notes' {
		$page = Format-DevPage $plan (New-PageNotes -Other '- Gone') (New-PageNotes -Other '- Gone too')
		$notes = Read-PageNotes $page.Replace("- Gone too", '').Replace('- Gone', '')
		$notes.OTHER | Should -BeNullOrEmpty
	}
	It 'reads only the total list of an old page, since it repeats the new changes' {
		$notes = Read-PageNotes "Automatically generated`n`n## New Changes (Since last build)`n### FIXES`n- A (#1)`n---`n## Total Changes (Since 0.9.3)`n### FIXES`n- B (#2)`n- A, edited (#1)"
		$notes.FIXES | Should -Be "- B (#2)`n- A, edited (#1)"
	}
	It 'fails instead of dropping text' {
		$page = Format-DevPage $plan (New-PageNotes -Fixes '- A') (New-PageNotes -Fixes '- B')
		{ Read-PageNotes $page.Replace('### FIXES', '### BUGS') } | Should -Throw "*unknown heading '### BUGS'*"
		{ Read-PageNotes $page.Replace('## Earlier Changes', '## Old Things') } | Should -Throw '*unknown heading*'
		{ Read-PageNotes $page.Replace("## New Changes (Since last build)", "## New Changes (Since last build)`nLoose text") } | Should -Throw "*outside of*'Loose text'*"
		{ Read-PageNotes 'Something else' } | Should -Throw '*no list of changes*'
	}
	It 'fails instead of shortening notes that are too long' {
		{ Format-DevPage $plan (New-PageNotes) (New-PageNotes -Fixes ("- word`n" * 20000)) } | Should -Throw '*by hand*'
	}
}

Describe 'State' {
	It 'is missing in a page without one' {
		ConvertFrom-StateComment 'Some text' | Should -BeNullOrEmpty
		ConvertFrom-StateComment $null | Should -BeNullOrEmpty
	}
	It 'fails if it is damaged or incomplete' {
		$comment = ConvertTo-StateComment @{ commit = 'a'; stable = '0.9.3'; core = @{}; assets = @{} }
		(ConvertFrom-StateComment "Text`r`n$comment`r`n").commit | Should -Be 'a'
		{ ConvertFrom-StateComment $comment.Substring(0, 60) } | Should -Throw '*damaged*'
		{ ConvertFrom-StateComment ($comment -replace 'v1 .{6}', 'v1 ') } | Should -Throw '*damaged*'
		{ ConvertFrom-StateComment (ConvertTo-StateComment @{ commit = 'a' }) } | Should -Throw "*no 'stable'*"
	}
}

Describe 'Page of the stable release' {
	It 'separates other changes' {
		Format-StablePage (New-PageNotes '- A' '- B' '- C') | Should -Be "### FEATURES`n- A`n`n### FIXES`n- B`n`n---`n### OTHER`n- C"
		Format-StablePage (New-PageNotes -Other '- C') | Should -Be "### OTHER`n- C"
	}
	It 'warns about notes of changes that are not in the release' {
		Format-StablePage (New-PageNotes -Fixes '- B') @('- later (#9)') | Should -BeLike "> ``[!WARNING``]*> - later (#9)`n`n### FIXES`n- B"
	}
}
