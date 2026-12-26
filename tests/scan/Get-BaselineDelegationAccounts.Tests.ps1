BeforeAll {
    # Go up two folders: tests\scan -> tests -> repo root
    $root = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
    . (Join-Path $root 'functions\Write-BaselineLog.ps1')
    . (Join-Path $root 'functions\scan\Get-BaselineDelegationAccounts.ps1')

    # Empty stand-ins, so the AD cmdlets can be mocked without AD
    function Get-ADUser {
        [CmdletBinding()]
        param($Filter, $Properties)
    }
    function Get-ADComputer {
        [CmdletBinding()]
        param($Filter, $Properties)
    }
}

Describe 'Get-BaselineDelegationAccounts' {

    BeforeEach {
        Mock Write-BaselineLog {}
    }

    Context 'when AD answers' {

        BeforeEach {
            Mock Get-ADUser { [PSCustomObject]@{ Name = 'svc-old' } }
            Mock Get-ADComputer { [PSCustomObject]@{ Name = 'SRV-01' } }
        }

        It 'adds ObjectType user to the users and computer to the computers' {
            $result = @(Get-BaselineDelegationAccounts)

            $result.Count | Should -Be 2
            ($result | Where-Object Name -eq 'svc-old').ObjectType | Should -Be 'user'
            ($result | Where-Object Name -eq 'SRV-01').ObjectType | Should -Be 'computer'
        }

        It 'asks for accounts trusted for delegation, for users and for computers' {
            $null = Get-BaselineDelegationAccounts

            Should -Invoke Get-ADUser -Times 1 -Exactly -ParameterFilter {
                $Filter -eq 'TrustedForDelegation -eq $true' -and $Properties -contains 'TrustedForDelegation'
            }
            Should -Invoke Get-ADComputer -Times 1 -Exactly -ParameterFilter {
                $Filter -eq 'TrustedForDelegation -eq $true' -and $Properties -contains 'TrustedForDelegation'
            }
        }
    }

    It 'returns only the computers when there are no users' {
        Mock Get-ADUser {}
        Mock Get-ADComputer { [PSCustomObject]@{ Name = 'SRV-01' } }

        $result = @(Get-BaselineDelegationAccounts)

        $result.Count | Should -Be 1
        $result.ObjectType | Should -Be 'computer'
    }

    Context 'when AD fails' {

        It 'throws an error with the reason when the users cannot be read' {
            Mock Get-ADUser { throw 'No access (fake)' }
            Mock Get-ADComputer {}

            { Get-BaselineDelegationAccounts } |
                Should -Throw -ExpectedMessage 'Could not read delegation settings: No access (fake)'
        }

        It 'throws an error with the reason when the computers cannot be read' {
            Mock Get-ADUser {}
            Mock Get-ADComputer { throw 'No access (fake)' }

            { Get-BaselineDelegationAccounts } |
                Should -Throw -ExpectedMessage 'Could not read delegation settings: No access (fake)'
        }

        It 'logs an error' {
            Mock Get-ADUser { throw 'No access (fake)' }

            try { $null = Get-BaselineDelegationAccounts } catch { }

            Should -Invoke Write-BaselineLog -Times 1 -Exactly -ParameterFilter {
                $Level -eq 'Error' -and $TestName -eq 'ScanDelegation'
            }
        }
    }
}
