BeforeAll {
    # Go up two folders: tests\drift -> tests -> repo root
    $root = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
    . (Join-Path $root 'functions\New-BaselineFinding.ps1')
    . (Join-Path $root 'functions\Write-BaselineLog.ps1')
    . (Join-Path $root 'functions\drift\Compare-BaselineFindings.ps1')

    # Small helper to put a fake earlier scan in a history folder
    function New-TestHistoryFile {
        param($Folder, $Name, $Findings)
        ConvertTo-Json -InputObject @($Findings) -Depth 3 | Set-Content -Path (Join-Path $Folder $Name) -Encoding utf8
    }

    # Three fake findings
    $a = New-BaselineFinding -CheckName 'GuestAccount' -Account 'Guest' -Setting 'Guest account is enabled' -Risk Medium -Explanation 'test'
    $b = New-BaselineFinding -CheckName 'UnsafeSettings' -Account 'pedro' -Setting 'PasswordNotRequired' -Risk Medium -Explanation 'test'
    $c = New-BaselineFinding -CheckName 'PasswordNeverExpires' -Account 'anissa' -Setting 'PasswordNeverExpires' -Risk Low -Explanation 'test'
}

Describe 'Compare-BaselineFindings' {

    BeforeEach {
        # A new, empty history folder for every test
        $history = Join-Path $TestDrive "history-$([guid]::NewGuid())"

        $null = New-Item -ItemType Directory -Path $history

        Mock Write-Host {}
        Mock Write-BaselineLog {}
    }

    It 'says it is the first scan when the history folder does not exist' {
        $missing = Join-Path $TestDrive "missing-$([guid]::NewGuid())"

        Compare-BaselineFindings -Findings @($a, $b) -HistoryPath $missing

        Should -Invoke Write-Host -Times 1 -Exactly -ParameterFilter {
            $Object -eq 'First scan: 2 findings, nothing to compare with.'
        }
    }

    It 'says it is the first scan when the history folder has no saved scans' {
        Compare-BaselineFindings -Findings @($a) -HistoryPath $history

        Should -Invoke Write-Host -Times 1 -Exactly -ParameterFilter {
            $Object -eq 'First scan: 1 findings, nothing to compare with.'
        }
    }

    It 'counts new, resolved and unchanged findings' {
        # Before: a and b. Now: b and c. So c is new, a is resolved, b is unchanged.
        New-TestHistoryFile -Folder $history -Name 'findings-20261220-010000.json' -Findings @($a, $b)

        Compare-BaselineFindings -Findings @($b, $c) -HistoryPath $history

        Should -Invoke Write-Host -Times 1 -Exactly -ParameterFilter {
            $Object -eq 'Since the last scan: 1 new, 1 resolved, 1 unchanged.'
        }
    }

    It 'counts everything as unchanged when nothing changed' {
        New-TestHistoryFile -Folder $history -Name 'findings-20261220-010000.json' -Findings @($a, $b)

        Compare-BaselineFindings -Findings @($a, $b) -HistoryPath $history

        Should -Invoke Write-Host -Times 1 -Exactly -ParameterFilter {
            $Object -eq 'Since the last scan: 0 new, 0 resolved, 2 unchanged.'
        }
    }

    It 'compares with the newest saved scan' {
        # The newer file is created first on purpose: the name decides, not the creation time
        New-TestHistoryFile -Folder $history -Name 'findings-20261220-020000.json' -Findings @($b)
        New-TestHistoryFile -Folder $history -Name 'findings-20261220-010000.json' -Findings @($a)

        Compare-BaselineFindings -Findings @($b) -HistoryPath $history

        Should -Invoke Write-Host -Times 1 -Exactly -ParameterFilter {
            $Object -eq 'Since the last scan: 0 new, 0 resolved, 1 unchanged.'
        }
    }

    It 'sees two findings as the same when check, account and setting match' {
        New-TestHistoryFile -Folder $history -Name 'findings-20261220-010000.json' -Findings @($a)
        # Same check, account and setting, but another risk and explanation
        $changed = New-BaselineFinding -CheckName 'GuestAccount' -Account 'Guest' -Setting 'Guest account is enabled' -Risk High -Explanation 'other text'

        Compare-BaselineFindings -Findings @($changed) -HistoryPath $history

        Should -Invoke Write-Host -Times 1 -Exactly -ParameterFilter {
            $Object -eq 'Since the last scan: 0 new, 0 resolved, 1 unchanged.'
        }
    }

    It 'counts everything as new when the previous scan was empty' {
        New-TestHistoryFile -Folder $history -Name 'findings-20261220-010000.json' -Findings @()

        Compare-BaselineFindings -Findings @($a) -HistoryPath $history

        Should -Invoke Write-Host -Times 1 -Exactly -ParameterFilter {
            $Object -eq 'Since the last scan: 1 new, 0 resolved, 0 unchanged.'
        }
    }

    It 'counts everything as resolved when there are no findings now' {
        New-TestHistoryFile -Folder $history -Name 'findings-20261220-010000.json' -Findings @($a, $b)

        Compare-BaselineFindings -Findings @() -HistoryPath $history

        Should -Invoke Write-Host -Times 1 -Exactly -ParameterFilter {
            $Object -eq 'Since the last scan: 0 new, 2 resolved, 0 unchanged.'
        }
    }

    It 'does not write anything to the history folder' {
        New-TestHistoryFile -Folder $history -Name 'findings-20261220-010000.json' -Findings @($a)

        Compare-BaselineFindings -Findings @($a, $b) -HistoryPath $history

        @(Get-ChildItem -Path $history).Count | Should -Be 1
    }

    It 'throws and logs an error when the previous scan cannot be read' {
        Set-Content -Path (Join-Path $history 'findings-20261220-010000.json') -Value 'this is not JSON {{{'

        { Compare-BaselineFindings -Findings @($a) -HistoryPath $history } |
            Should -Throw -ExpectedMessage 'Could not read the previous scan*'

        Should -Invoke Write-BaselineLog -Times 1 -Exactly -ParameterFilter {
            $Level -eq 'Error' -and $TestName -eq 'Drift'
        }
    }

    It 'rejects an empty history path' {
        { Compare-BaselineFindings -Findings @($a) -HistoryPath '' } | Should -Throw
    }
}
