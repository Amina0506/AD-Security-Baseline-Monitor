BeforeAll {
    # Go up two folders: tests\checks -> tests -> repo root
    $root = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
    . (Join-Path $root 'functions\New-BaselineFinding.ps1')
    . (Join-Path $root 'functions\checks\Get-UnconstrainedDelegationFindings.ps1')

    # Small helpers to make a fake user and a fake computer as the scan returns them
    function New-TestDelegationUser {
        param($Name)
        [PSCustomObject]@{ ObjectType = 'user'; Name = $Name; SamAccountName = $Name }
    }
    function New-TestDelegationComputer {
        param($Name)
        [PSCustomObject]@{ ObjectType = 'computer'; Name = $Name; SamAccountName = "$Name$" }
    }
}

Describe 'Get-UnconstrainedDelegationFindings' {

    It 'reports a user with unconstrained delegation and fills the fields' {
        $user = New-TestDelegationUser -Name 'svc-old'

        $result = @(Get-UnconstrainedDelegationFindings -Accounts @($user) -Exceptions @('DC01') -BaseRisk High)

        $result.Count | Should -Be 1
        $result[0].CheckName   | Should -Be 'UnconstrainedDelegation'
        $result[0].Account     | Should -Be 'svc-old'
        $result[0].Setting     | Should -Be 'Unconstrained delegation'
        $result[0].Risk        | Should -Be 'High'
        $result[0].Explanation | Should -Be 'This account can impersonate any user that connects to it. If it is taken over, so is everyone who used it.'
        $result[0].Evidence    | Should -Be 'Type: user'
    }

    It 'shows a computer by its name and not by its logon name with a dollar sign' {
        $computer = New-TestDelegationComputer -Name 'SRV-01'

        $result = @(Get-UnconstrainedDelegationFindings -Accounts @($computer) -Exceptions @('DC01') -BaseRisk High)

        $result[0].Account  | Should -Be 'SRV-01'
        $result[0].Evidence | Should -Be 'Type: computer'
    }

    It 'skips an account that is in the exception list' {
        $dc = New-TestDelegationComputer -Name 'DC01'

        @(Get-UnconstrainedDelegationFindings -Accounts @($dc) -Exceptions @('DC01') -BaseRisk High).Count | Should -Be 0
    }

    It 'only skips the exceptions and still reports the others' {
        $dc = New-TestDelegationComputer -Name 'DC01'
        $server = New-TestDelegationComputer -Name 'SRV-01'
        $user = New-TestDelegationUser -Name 'svc-old'

        $result = @(Get-UnconstrainedDelegationFindings -Accounts @($dc, $server, $user) -Exceptions @('DC01') -BaseRisk High)

        $result.Count | Should -Be 2
        $result.Account | Should -Contain 'SRV-01'
        $result.Account | Should -Contain 'svc-old'
    }

    It 'reports everything when the exception list is empty' {
        $dc = New-TestDelegationComputer -Name 'DC01'

        @(Get-UnconstrainedDelegationFindings -Accounts @($dc) -Exceptions @() -BaseRisk High).Count | Should -Be 1
    }

    It 'returns nothing for an empty list of accounts' {
        @(Get-UnconstrainedDelegationFindings -Accounts @() -Exceptions @('DC01') -BaseRisk High).Count | Should -Be 0
    }

    It 'uses the base risk it is given' {
        $user = New-TestDelegationUser -Name 'svc-old'

        $result = @(Get-UnconstrainedDelegationFindings -Accounts @($user) -Exceptions @() -BaseRisk Low)

        $result[0].Risk | Should -Be 'Low'
    }

    It 'rejects a base risk that is not allowed' {
        { Get-UnconstrainedDelegationFindings -Accounts @() -Exceptions @() -BaseRisk 'Critical' } | Should -Throw
    }
}
