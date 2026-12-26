BeforeAll {
    # Go up two folders: tests\scan -> tests -> repo root
    $root = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
    . (Join-Path $root 'functions\Write-BaselineLog.ps1')
    . (Join-Path $root 'functions\scan\Get-BaselineUsers.ps1')

    # Empty stand-in, so Get-ADUser can be mocked without AD
    function Get-ADUser {
        [CmdletBinding()]
        param($Filter, $SearchBase, $Properties)
    }

    $types = @{
        StandardUsers = 'OU=Gebruikers,DC=amina,DC=local'
        Admins        = 'OU=Beheerders,DC=amina,DC=local'
    }
}

Describe 'Get-BaselineUsers' {

    BeforeEach {
        Mock Write-BaselineLog {}
    }

    Context 'when AD answers' {

        BeforeEach {
            # Each OU has its own fake user
            Mock Get-ADUser { [PSCustomObject]@{ SamAccountName = 'pedro' } } -ParameterFilter { $SearchBase -eq 'OU=Gebruikers,DC=amina,DC=local' }
            Mock Get-ADUser { [PSCustomObject]@{ SamAccountName = 'stefan' } } -ParameterFilter { $SearchBase -eq 'OU=Beheerders,DC=amina,DC=local' }
        }

        It 'adds the account type to every user' {
            $result = @(Get-BaselineUsers -AccountTypes $types)

            $result.Count | Should -Be 2
            ($result | Where-Object SamAccountName -eq 'pedro').AccountType | Should -Be 'StandardUsers'
            ($result | Where-Object SamAccountName -eq 'stefan').AccountType | Should -Be 'Admins'
        }

        It 'reads each OU exactly once' {
            $null = Get-BaselineUsers -AccountTypes $types

            Should -Invoke Get-ADUser -Times 1 -Exactly -ParameterFilter { $SearchBase -eq 'OU=Gebruikers,DC=amina,DC=local' }
            Should -Invoke Get-ADUser -Times 1 -Exactly -ParameterFilter { $SearchBase -eq 'OU=Beheerders,DC=amina,DC=local' }
        }

        It 'asks for all the properties the checks need' {
            $null = Get-BaselineUsers -AccountTypes $types

            Should -Invoke Get-ADUser -Times 2 -Exactly -ParameterFilter {
                ($Properties -contains 'PasswordNeverExpires') -and
                ($Properties -contains 'PasswordLastSet') -and
                ($Properties -contains 'LastLogonDate') -and
                ($Properties -contains 'lastLogonTimestamp') -and
                ($Properties -contains 'whenCreated') -and
                ($Properties -contains 'PasswordNotRequired') -and
                ($Properties -contains 'DoesNotRequirePreAuth') -and
                ($Properties -contains 'ServicePrincipalNames')
            }
        }
    }

    Context 'when AD fails' {

        BeforeEach {
            Mock Get-ADUser { throw 'No access (fake)' }
        }

        It 'throws an error that names the account type' {
            { Get-BaselineUsers -AccountTypes @{ StandardUsers = 'OU=Gebruikers,DC=amina,DC=local' } } |
            Should -Throw -ExpectedMessage 'Could not read StandardUsers users from*'
        }

        It 'logs an error' {
            try { $null = Get-BaselineUsers -AccountTypes @{ StandardUsers = 'OU=Gebruikers,DC=amina,DC=local' } } catch { }

            Should -Invoke Write-BaselineLog -Times 1 -Exactly -ParameterFilter {
                $Level -eq 'Error' -and $TestName -eq 'ScanUsers'
            }
        }
    }

    It 'returns nothing and does not ask AD when there are no account types' {
        Mock Get-ADUser {}

        @(Get-BaselineUsers -AccountTypes @{}).Count | Should -Be 0
        Should -Invoke Get-ADUser -Times 0 -Exactly
    }

    It 'rejects $null as account types' {
        { Get-BaselineUsers -AccountTypes $null } | Should -Throw
    }
}
