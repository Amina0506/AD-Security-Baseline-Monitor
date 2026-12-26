BeforeAll {
    # Load the real function
    $root = Split-Path $PSScriptRoot -Parent
    . (Join-Path $root 'functions\Write-BaselineLog.ps1')
}

Describe 'Write-BaselineLog' {

    BeforeEach {
        # A new log file name for every test, so tests do not share lines
        $path = Join-Path $TestDrive "log-$([guid]::NewGuid()).jsonl"
    }

    It 'writes one JSON line with the five fields' {
        Write-BaselineLog -Level Info -TestName 'Scan' -Message 'Scan started' -Path $path

        $lines = @(Get-Content -Path $path)
        $lines.Count | Should -Be 1

        $entry = $lines[0] | ConvertFrom-Json
        $entry.Level    | Should -Be 'Info'
        $entry.TestName | Should -Be 'Scan'
        $entry.Message  | Should -Be 'Scan started'
        $entry.User     | Should -Be ([Environment]::UserName)
        { [datetime]$entry.Timestamp } | Should -Not -Throw
    }

    It 'adds a line and keeps the old ones' {
        Write-BaselineLog -Level Info -TestName 'Scan' -Message 'first' -Path $path
        Write-BaselineLog -Level Warning -TestName 'Scan' -Message 'second' -Path $path

        $lines = @(Get-Content -Path $path)
        $lines.Count | Should -Be 2
        ($lines[0] | ConvertFrom-Json).Message | Should -Be 'first'
        ($lines[1] | ConvertFrom-Json).Message | Should -Be 'second'
    }

    It 'creates the folder when it does not exist' {
        $newPath = Join-Path $TestDrive 'new\folder\log.jsonl'

        Write-BaselineLog -Level Info -TestName 'Scan' -Message 'hello' -Path $newPath

        Test-Path -Path $newPath | Should -BeTrue
    }

    It 'rejects a level that is not allowed' {
        { Write-BaselineLog -Level 'Debug' -TestName 'Scan' -Message 'x' -Path $path } |
            Should -Throw
    }

    It 'only gives a warning when the log cannot be written' {
        # A file where the folder should be: writing underneath it fails
        $blocker = Join-Path $TestDrive 'blocker.txt'
        Set-Content -Path $blocker -Value 'x'
        $badPath = Join-Path $blocker 'log.jsonl'

        # No crash here: if the function throws, the test fails by itself
        Write-BaselineLog -Level Info -TestName 'Scan' -Message 'x' -Path $badPath -WarningVariable warn -WarningAction SilentlyContinue

        $warn | Should -Not -BeNullOrEmpty
        "$warn" | Should -BeLike 'Could not write to the log*'
    }
}
