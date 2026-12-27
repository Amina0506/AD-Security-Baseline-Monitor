BeforeAll {
    # Go up two folders: tests\drift -> tests -> repo root
    $root = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
    . (Join-Path $root 'functions\New-BaselineFinding.ps1')
    . (Join-Path $root 'functions\Write-BaselineLog.ps1')
    . (Join-Path $root 'functions\drift\Save-BaselineFindings.ps1')

    # Two fake findings
    $findings = @(
        New-BaselineFinding -CheckName 'GuestAccount' -Account 'Guest' -Setting 'Guest account is enabled' -Risk Medium -Explanation 'test'
        New-BaselineFinding -CheckName 'UnsafeSettings' -Account 'pedro' -Setting 'PasswordNotRequired' -Risk Medium -Explanation 'test'
    )
}

Describe 'Save-BaselineFindings' {

    BeforeEach {
        # A new file name for every test
        $path = Join-Path $TestDrive "findings-$([guid]::NewGuid()).json"
        Mock Write-BaselineLog {}
    }

    It 'returns the path and the file exists' {
        $result = Save-BaselineFindings -Findings $findings -Path $path

        $result | Should -Be $path
        Test-Path -Path $path | Should -BeTrue
    }

    It 'writes the findings as JSON that can be read back' {
        $null = Save-BaselineFindings -Findings $findings -Path $path

        $saved = Get-Content -Path $path -Raw | ConvertFrom-Json

        $saved.Count | Should -Be 2
        ($saved | Where-Object Account -eq 'pedro').CheckName | Should -Be 'UnsafeSettings'
        ($saved | Where-Object Account -eq 'Guest').Setting | Should -Be 'Guest account is enabled'
    }

    It 'writes a list, also with only one finding' {
        $null = Save-BaselineFindings -Findings @($findings[0]) -Path $path

        (Get-Content -Path $path -Raw).TrimStart().StartsWith('[') | Should -BeTrue
    }

    It 'writes an empty list when there are no findings' {
        $null = Save-BaselineFindings -Findings @() -Path $path

        ((Get-Content -Path $path -Raw) -replace '\s', '') | Should -Be '[]'
    }

    It 'creates the folder when it does not exist' {
        $newPath = Join-Path $TestDrive 'new\history\findings.json'

        $null = Save-BaselineFindings -Findings $findings -Path $newPath

        Test-Path -Path $newPath | Should -BeTrue
    }

    It 'writes an info line to the log with the number of findings' {
        $null = Save-BaselineFindings -Findings $findings -Path $path

        Should -Invoke Write-BaselineLog -Times 1 -Exactly -ParameterFilter {
            $Level -eq 'Info' -and $TestName -eq 'Drift' -and $Message -like 'Saved 2 findings*'
        }
    }

    It 'throws and logs an error when the file cannot be written' {
        # A file where the folder should be: writing underneath it fails
        $blocker = Join-Path $TestDrive 'blocker.txt'
        Set-Content -Path $blocker -Value 'x'
        $badPath = Join-Path $blocker 'findings.json'

        { Save-BaselineFindings -Findings $findings -Path $badPath } |
            Should -Throw -ExpectedMessage 'Could not save the findings*'

        Should -Invoke Write-BaselineLog -Times 1 -Exactly -ParameterFilter {
            $Level -eq 'Error' -and $TestName -eq 'Drift'
        }
    }

    It 'rejects an empty path' {
        { Save-BaselineFindings -Findings $findings -Path '' } | Should -Throw
    }
}
