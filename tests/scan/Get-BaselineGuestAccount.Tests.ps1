BeforeAll {
    # Go up two folders: tests\scan -> tests -> repo root
    $root = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
    . (Join-Path $root 'functions\Write-BaselineLog.ps1')
    . (Join-Path $root 'functions\scan\Get-BaselineGuestAccount.ps1')

    # Empty stand-ins, so the AD cmdlets can be mocked without AD
    function Get-ADDomain {
        [CmdletBinding()]
        param()
    }
    function Get-ADUser {
        [CmdletBinding()]
        param($Identity)
    }
}

Describe 'Get-BaselineGuestAccount' {

    BeforeEach {
        Mock Write-BaselineLog {}
    }

    Context 'when AD answers' {

        BeforeEach {
            Mock Get-ADDomain { [PSCustomObject]@{ DomainSID = [PSCustomObject]@{ Value = 'S-1-5-21-111-222-333' } } }
            # A renamed Guest account, to show it is found by ID and not by name
            Mock Get-ADUser { [PSCustomObject]@{ SamAccountName = 'Gast'; Enabled = $false } }
        }

        It 'returns the Guest account' {
            $result = Get-BaselineGuestAccount

            $result.SamAccountName | Should -Be 'Gast'
            $result.Enabled | Should -BeFalse
        }

        It 'looks the account up by the domain SID followed by -501' {
            $null = Get-BaselineGuestAccount

            Should -Invoke Get-ADUser -Times 1 -Exactly -ParameterFilter { $Identity -eq 'S-1-5-21-111-222-333-501' }
        }
    }

    Context 'when AD fails' {

        It 'throws an error with the reason when the domain cannot be read' {
            Mock Get-ADDomain { throw 'Domain down (fake)' }

            { Get-BaselineGuestAccount } |
            Should -Throw -ExpectedMessage 'Could not read the Guest account: Domain down (fake)'
        }

        It 'throws an error with the reason when the account cannot be read' {
            Mock Get-ADDomain { [PSCustomObject]@{ DomainSID = [PSCustomObject]@{ Value = 'S-1-5-21-111-222-333' } } }
            Mock Get-ADUser { throw 'No access (fake)' }

            { Get-BaselineGuestAccount } |
            Should -Throw -ExpectedMessage 'Could not read the Guest account: No access (fake)'
        }

        It 'logs an error' {
            Mock Get-ADDomain { throw 'Domain down (fake)' }

            try { $null = Get-BaselineGuestAccount } catch { }

            Should -Invoke Write-BaselineLog -Times 1 -Exactly -ParameterFilter {
                $Level -eq 'Error' -and $TestName -eq 'ScanGuestAccount'
            }
        }
    }
}
