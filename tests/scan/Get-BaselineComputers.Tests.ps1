BeforeAll {
    # Go up two folders: tests\scan -> tests -> repo root
    $root = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
    . (Join-Path $root 'functions\Write-BaselineLog.ps1')
    . (Join-Path $root 'functions\scan\Get-BaselineComputers.ps1')

    # Empty stand-in, so Get-ADComputer can be mocked without AD
    function Get-ADComputer {
        [CmdletBinding()]
        param($Filter, $Properties)
    }
}

Describe 'Get-BaselineComputers' {

    BeforeEach {
        Mock Write-BaselineLog {}
    }

    Context 'when AD answers' {

        BeforeEach {
            Mock Get-ADComputer {
                [PSCustomObject]@{ Name = 'PC-01' }
                [PSCustomObject]@{ Name = 'PC-02' }
            }
        }

        It 'returns the computers from AD' {
            $result = @(Get-BaselineComputers)

            $result.Count | Should -Be 2
            $result.Name | Should -Contain 'PC-01'
            $result.Name | Should -Contain 'PC-02'
        }

        It 'reads all computers' {
            $null = Get-BaselineComputers

            Should -Invoke Get-ADComputer -Times 1 -Exactly -ParameterFilter { $Filter -eq '*' }
        }

        It 'asks for all the properties the checks need' {
            $null = Get-BaselineComputers

            Should -Invoke Get-ADComputer -Times 1 -Exactly -ParameterFilter {
                ($Properties -contains 'LastLogonDate') -and
                ($Properties -contains 'PasswordLastSet') -and
                ($Properties -contains 'whenCreated')
            }
        }
    }

    Context 'when AD fails' {

        BeforeEach {
            Mock Get-ADComputer { throw 'No access (fake)' }
        }

        It 'throws an error with the reason' {
            { Get-BaselineComputers } |
                Should -Throw -ExpectedMessage 'Could not read computers: No access (fake)'
        }

        It 'logs an error' {
            try { $null = Get-BaselineComputers } catch { }

            Should -Invoke Write-BaselineLog -Times 1 -Exactly -ParameterFilter {
                $Level -eq 'Error' -and $TestName -eq 'ScanComputers'
            }
        }
    }

    It 'returns nothing when there are no computers' {
        Mock Get-ADComputer {}

        @(Get-BaselineComputers).Count | Should -Be 0
    }
}
