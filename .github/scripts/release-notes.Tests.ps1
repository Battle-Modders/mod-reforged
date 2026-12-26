# Run with: Invoke-Pester .github/scripts (needs Pester 5 or newer)
BeforeAll {
	Import-Module "$PSScriptRoot/release-tools.psm1", "$PSScriptRoot/release-page.psm1", "$PSScriptRoot/release-notes.psm1" -Force

	function New-Commit([string]$Digit, [string]$Section = 'FIXES', [string]$Header = "Change $Digit") {
		return [ordered]@{ sha = $Digit * 40; section = $Section; prefix = ''; header = $Header; body = "Body $Digit"; pr = $Digit }
	}
}

Describe 'Get-NoteCommits' {
	BeforeAll {
		$repo = Join-Path $TestDrive 'repo'
		git init -q $repo
		Push-Location $repo
		git config user.name test
		git config user.email test@example.com
		git config commit.gpgsign false
		foreach ($message in 'chore: start', "feat: add ä thing (#12)`n`nLine one`nLine | two`n`n---------`n`nCo-authored-by: A <a@example.com>", 'fix(vanilla): repair it', 'ci: skip me', 'docs(readme): skip me', 'refactor!: change it') {
			git commit -q --allow-empty -m $message
		}
		$commits = @(Get-NoteCommits HEAD~5 HEAD)
	}
	AfterAll { Pop-Location }

	It 'sorts commits into sections and skips internal ones' {
		$commits.section | Should -Be 'FEATURES', 'FIXES', 'OTHER'
		$commits.header | Should -Be 'add ä thing', 'repair it', 'refactor!: change it'
		$commits[0].pr | Should -Be '12'
		$commits[0].body | Should -Be "Line one`nLine | two"
		$commits[1].prefix | Should -Be 'Vanilla Fix: '
	}
	It 'returns nothing for an empty range' {
		@(Get-NoteCommits HEAD HEAD).Count | Should -Be 0
	}
}

Describe 'ConvertFrom-AiResponse' {
	It 'drops unknown and repeated ids, and everything that looks like a reference' {
		$json = '[{"id":"c1","text":"- Fixed it (#99) [abc1234]","details":["one"," "]},{"id":"c1","text":"again"},{"id":"c9","text":"invented"}]'
		$texts = ConvertFrom-AiResponse $json 'c1', 'c2' 3>$null
		$texts.Keys | Should -Be 'c1'
		$texts.c1.text | Should -Be 'Fixed it'
		$texts.c1.details | Should -Be 'one'
	}
	It 'fails without a usable entry' {
		{ ConvertFrom-AiResponse '[]' 'c1' } | Should -Throw '*no usable entries*'
	}
}

Describe 'Invoke-Ai' {
	BeforeAll {
		Mock -ModuleName release-notes Start-Sleep { $global:TestWaits += $Seconds }
		Mock -ModuleName release-notes Invoke-RestMethod {
			$model = $Uri -replace '.*/models/' -replace ':.*'
			$global:TestCalls += $model
			$status = $global:TestErrors[$model] | Select-Object -Index (@($global:TestCalls -eq $model).Count - 1)
			if ($status) {
				$response = [Net.Http.HttpResponseMessage]::new([Net.HttpStatusCode]$status)
				throw [Microsoft.PowerShell.Commands.HttpResponseException]::new("Error $status", $response)
			}
			return @{ candidates = @(@{ content = @{ parts = @(@{ text = '[{"id": "c1", "text": "Text"}]' }) } }) }
		}
		function Invoke-Test($Errors) {
			$global:TestCalls = @()
			$global:TestWaits = @()
			$global:TestErrors = $Errors
			return Invoke-Ai -Items @{ id = 'c1' } -ApiKey key -Models a, b -WarningAction SilentlyContinue
		}
	}
	AfterAll { Remove-Variable TestCalls, TestWaits, TestErrors -Scope Global }

	It 'asks the same model again after a temporary error' {
		(Invoke-Test @{ a = 503, 500 }).c1.text | Should -Be 'Text'
		$TestCalls | Should -Be a, a, a
		$TestWaits | Should -Be 5, 15
	}
	It 'asks the next model after three temporary errors' {
		(Invoke-Test @{ a = 503, 503, 503 }).c1.text | Should -Be 'Text'
		$TestCalls | Should -Be a, a, a, b
	}
	It 'asks the next model right away after the error <_>' -ForEach 404, 429 {
		(Invoke-Test @{ a = @($_) }).c1.text | Should -Be 'Text'
		$TestCalls | Should -Be a, b
		$TestWaits | Should -BeNullOrEmpty
	}
	It 'returns nothing if all models fail' {
		Invoke-Test @{ a = @(404); b = @(400) } | Should -BeNullOrEmpty
	}
}

Describe 'New-Notes' {
	It 'asks the AI in batches and falls back to the title' {
		$global:TestBatches = @()
		Mock -ModuleName release-notes Invoke-Ai {
			$global:TestBatches += @($Items).Count
			if ($global:TestBatches.Count -eq 1) { return @{ c1 = @{ text = 'Written by the AI'; details = @('Detail') } } }
		}
		$commits = 0..29 | ForEach-Object { New-Commit '1' 'FIXES' "Title $_" }
		$notes = New-Notes -Repo o/r -Commits $commits -UseAi -ApiKey key -Models m
		$global:TestBatches | Should -Be 25, 5
		$notes.ai | Should -BeTrue
		$notes.FIXES | Should -BeLike "- Written by the AI (#1)`n    - Detail`n- Title 1 (#1)`n*- Title 29 (#1)"
		Remove-Variable TestBatches -Scope Global
	}
	It 'uses titles and descriptions without the AI' {
		$notes = New-Notes -Repo o/r -Commits (New-Commit '1' 'FEATURES'), (New-Commit '3' 'OTHER')
		$notes.FEATURES | Should -Be "- Change 1 (#1)`n  Body 1"
		$notes.OTHER | Should -Be "- Change 3 (#3)`n  Body 3"
		$notes.ai | Should -BeFalse
	}
	It 'returns empty notes without commits' {
		Format-PageNotes (New-Notes -Repo o/r -Commits @()) | Should -BeNullOrEmpty
	}
}

Describe 'New-DevMessage' {
	It 'announces what is new' {
		$plan = @{
			tag = 'dev-latest'
			core = @{ version = '0.9.4-dev.1+bbbbbbb'; url = 'https://example.com/core'; build = $true }
			assets = @{ version = '0.1.4'; url = 'https://example.com/assets'; build = $false }
		}
		$text = (New-DevMessage o/r $plan (New-PageNotes -Fixes '- Fixed (#1)')).embeds[0].description
		$text | Should -BeLike '*Core (New)`](https://example.com/core)*Assets (Same as last build)`](https://example.com/assets)*- Fixed*'
	}
}
