BeforeAll {
    # Go up two folders: tests\scan -> tests -> repo root
    $root = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
    . (Join-Path $root 'functions\Write-BaselineLog.ps1')
    . (Join-Path $root 'functions\scan\Get-BaselineDisabledUsers.ps1')

    # Empty stand-in, so Get-ADUser can be mocked without AD
    function Get-ADUser {
        [CmdletBinding()]
        param($Filter, $Properties)
    }
}

Describe 'Get-BaselineDisabledUsers' {

    BeforeEach {
        Mock Write-BaselineLog {}
    }

    Context 'when AD answers' {

        BeforeEach {
            Mock Get-ADUser {
                [PSCustomObject]@{ SamAccountName = 'oud-admin'; MemberOf = @('CN=Domain Admins,CN=Users,DC=amina,DC=local') }
            }
        }

        It 'returns the disabled users with their groups' {
            $result = @(Get-BaselineDisabledUsers)

            $result.Count | Should -Be 1
            $result.SamAccountName | Should -Be 'oud-admin'
            $result.MemberOf | Should -Contain 'CN=Domain Admins,CN=Users,DC=amina,DC=local'
        }

        It 'only asks for disabled users' {
            $null = Get-BaselineDisabledUsers

            Should -Invoke Get-ADUser -Times 1 -Exactly -ParameterFilter { $Filter -eq 'Enabled -eq $false' }
        }

        It 'asks for the MemberOf property' {
            $null = Get-BaselineDisabledUsers

            Should -Invoke Get-ADUser -Times 1 -Exactly -ParameterFilter { $Properties -contains 'MemberOf' }
        }
    }

    Context 'when AD fails' {

        BeforeEach {
            Mock Get-ADUser { throw 'No access (fake)' }
        }

        It 'throws an error with the reason' {
            { Get-BaselineDisabledUsers } |
            Should -Throw -ExpectedMessage 'Could not read disabled users: No access (fake)'
        }

        It 'logs an error' {
            try { $null = Get-BaselineDisabledUsers } catch { }

            Should -Invoke Write-BaselineLog -Times 1 -Exactly -ParameterFilter {
                $Level -eq 'Error' -and $TestName -eq 'ScanDisabledUsers'
            }
        }
    }

    It 'returns nothing when there are no disabled users' {
        Mock Get-ADUser {}

        @(Get-BaselineDisabledUsers).Count | Should -Be 0
    }
}
