BeforeAll {
    # Go up two folders: tests\scan -> tests -> repo root
    $root = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
    . (Join-Path $root 'functions\Write-BaselineLog.ps1')
    . (Join-Path $root 'functions\scan\Get-BaselineOrganizationalUnits.ps1')

    # Empty stand-in, so Get-ADOrganizationalUnit can be mocked without AD
    function Get-ADOrganizationalUnit {
        [CmdletBinding()]
        param($Filter, $Properties)
    }
}

Describe 'Get-BaselineOrganizationalUnits' {

    BeforeEach {
        Mock Write-BaselineLog {}
    }

    Context 'when AD answers' {

        BeforeEach {
            Mock Get-ADOrganizationalUnit {
                [PSCustomObject]@{ Name = 'Gebruikers'; ProtectedFromAccidentalDeletion = $true }
                [PSCustomObject]@{ Name = 'Workstations'; ProtectedFromAccidentalDeletion = $false }
            }
        }

        It 'returns the OUs from AD with their protection setting' {
            $result = @(Get-BaselineOrganizationalUnits)

            $result.Count | Should -Be 2
            ($result | Where-Object Name -eq 'Gebruikers').ProtectedFromAccidentalDeletion | Should -BeTrue
            ($result | Where-Object Name -eq 'Workstations').ProtectedFromAccidentalDeletion | Should -BeFalse
        }

        It 'reads all OUs' {
            $null = Get-BaselineOrganizationalUnits

            Should -Invoke Get-ADOrganizationalUnit -Times 1 -Exactly -ParameterFilter { $Filter -eq '*' }
        }

        It 'asks for the protection property' {
            $null = Get-BaselineOrganizationalUnits

            Should -Invoke Get-ADOrganizationalUnit -Times 1 -Exactly -ParameterFilter {
                $Properties -contains 'ProtectedFromAccidentalDeletion'
            }
        }
    }

    Context 'when AD fails' {

        BeforeEach {
            Mock Get-ADOrganizationalUnit { throw 'No access (fake)' }
        }

        It 'throws an error with the reason' {
            { Get-BaselineOrganizationalUnits } |
            Should -Throw -ExpectedMessage 'Could not read OUs: No access (fake)'
        }

        It 'logs an error' {
            try { $null = Get-BaselineOrganizationalUnits } catch { }

            Should -Invoke Write-BaselineLog -Times 1 -Exactly -ParameterFilter {
                $Level -eq 'Error' -and $TestName -eq 'ScanOrganizationalUnits'
            }
        }
    }

    It 'returns nothing when there are no OUs' {
        Mock Get-ADOrganizationalUnit {}

        @(Get-BaselineOrganizationalUnits).Count | Should -Be 0
    }
}
