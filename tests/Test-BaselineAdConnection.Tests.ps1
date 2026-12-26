BeforeAll {
    # Load the real functions
    $root = Split-Path $PSScriptRoot -Parent
    . (Join-Path $root 'functions\Write-BaselineLog.ps1')
    . (Join-Path $root 'functions\Test-BaselineAdConnection.ps1')

    # Empty stand-in, so Get-ADDomain can be mocked without AD
    function Get-ADDomain { [CmdletBinding()] param() }
}

Describe 'Test-BaselineAdConnection' {

    BeforeEach {
        Mock Write-BaselineLog {}
    }

    It 'returns true and logs nothing when AD can be reached' {
        Mock Get-ADDomain { }

        Test-BaselineAdConnection | Should -BeTrue
        Should -Invoke Write-BaselineLog -Times 0 -Exactly
    }

    It 'returns false when AD cannot be reached' {
        Mock Get-ADDomain { throw 'Server down (fake)' }

        Test-BaselineAdConnection | Should -BeFalse
    }

    It 'logs an error with the reason when AD cannot be reached' {
        Mock Get-ADDomain { throw 'Server down (fake)' }

        $null = Test-BaselineAdConnection

        Should -Invoke Write-BaselineLog -Times 1 -Exactly -ParameterFilter {
            $Level -eq 'Error' -and $TestName -eq 'AdConnection' -and $Message -like '*Server down (fake)*'
        }
    }
}
