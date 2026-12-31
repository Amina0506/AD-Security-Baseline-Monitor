BeforeAll {
    # Load the real function
    $root = Split-Path $PSScriptRoot -Parent
    . (Join-Path $root 'functions\Test-BaselineCheckAllowed.ps1')
}

Describe 'Test-BaselineCheckAllowed' {

    It 'case <Case>: gives <Expected> for <Name>' -ForEach @(
        @{ Case = 'All'; Checks = @('All'); Name = 'CriticalGroups'; Expected = $true }
        @{ Case = 'check in the list'; Checks = @('InactiveAccounts', 'GuestAccount'); Name = 'GuestAccount'; Expected = $true }
        @{ Case = 'check not in the list'; Checks = @('InactiveAccounts', 'GuestAccount'); Name = 'CriticalGroups'; Expected = $false }
        @{ Case = 'empty list'; Checks = @(); Name = 'GuestAccount'; Expected = $false }
    ) {
        $access = [PSCustomObject]@{ Checks = $Checks }

        Test-BaselineCheckAllowed -Access $access -CheckName $Name | Should -Be $Expected
    }

    It 'returns a true or false value' {
        $access = [PSCustomObject]@{ Checks = @('All') }

        Test-BaselineCheckAllowed -Access $access -CheckName 'GuestAccount' | Should -BeOfType [bool]
    }

    It 'rejects $null as access' {
        { Test-BaselineCheckAllowed -Access $null -CheckName 'GuestAccount' } | Should -Throw
    }

    It 'rejects an empty check name' {
        $access = [PSCustomObject]@{ Checks = @('All') }

        { Test-BaselineCheckAllowed -Access $access -CheckName '' } | Should -Throw
    }
}
