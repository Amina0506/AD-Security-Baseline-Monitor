BeforeAll {
    # Go up two folders: tests\checks -> tests -> repo root
    $root = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
    . (Join-Path $root 'functions\New-BaselineFinding.ps1')
    . (Join-Path $root 'functions\checks\Get-DisabledInCriticalGroupFindings.ps1')

    # Small helper to make a fake disabled user with the groups it is a member of
    function New-TestDisabledUser {
        param($Name, $Groups)
        [PSCustomObject]@{
            SamAccountName = $Name
            MemberOf       = @($Groups | ForEach-Object { "CN=$_,CN=Users,DC=amina,DC=local" })
        }
    }

    # Only the names of the groups are used by the check, not the allowed lists
    $critical = @{
        'Domain Admins'     = @('Administrator')
        'Enterprise Admins' = @('Administrator')
    }
}

Describe 'Get-DisabledInCriticalGroupFindings' {

    It 'reports a disabled user in a critical group and fills the fields' {
        $user = New-TestDisabledUser -Name 'oud-admin' -Groups @('Domain Admins')

        $result = @(Get-DisabledInCriticalGroupFindings -DisabledUsers @($user) -CriticalGroups $critical -BaseRisk Medium)

        $result.Count | Should -Be 1
        $result[0].CheckName   | Should -Be 'DisabledInCriticalGroup'
        $result[0].Account     | Should -Be 'oud-admin'
        $result[0].Setting     | Should -Be 'Disabled but member of Domain Admins'
        $result[0].Risk        | Should -Be 'Medium'
        $result[0].Explanation | Should -Be 'The account is disabled but still a member of Domain Admins. If someone enables it again, it has those rights immediately.'
        $result[0].Evidence    | Should -Be 'Direct member of Domain Admins'
    }

    It 'does not report a disabled user in a group that is not critical' {
        $user = New-TestDisabledUser -Name 'pedro' -Groups @('Helpdesk')

        @(Get-DisabledInCriticalGroupFindings -DisabledUsers @($user) -CriticalGroups $critical -BaseRisk Medium).Count | Should -Be 0
    }

    It 'only reports the critical group when a user is in several groups' {
        $user = New-TestDisabledUser -Name 'oud-admin' -Groups @('Helpdesk', 'Domain Admins', 'Backup Operators')

        $result = @(Get-DisabledInCriticalGroupFindings -DisabledUsers @($user) -CriticalGroups $critical -BaseRisk Medium)

        $result.Count | Should -Be 1
        $result[0].Setting | Should -Be 'Disabled but member of Domain Admins'
    }

    It 'gives one finding per critical group' {
        $user = New-TestDisabledUser -Name 'oud-admin' -Groups @('Domain Admins', 'Enterprise Admins')

        $result = @(Get-DisabledInCriticalGroupFindings -DisabledUsers @($user) -CriticalGroups $critical -BaseRisk Medium)

        $result.Count | Should -Be 2
        $result.Setting | Should -Contain 'Disabled but member of Domain Admins'
        $result.Setting | Should -Contain 'Disabled but member of Enterprise Admins'
    }

    It 'does not fail for a user without any group' {
        $user = [PSCustomObject]@{ SamAccountName = 'pedro'; MemberOf = $null }

        @(Get-DisabledInCriticalGroupFindings -DisabledUsers @($user) -CriticalGroups $critical -BaseRisk Medium).Count | Should -Be 0
    }

    It 'uses the base risk it is given' {
        $user = New-TestDisabledUser -Name 'oud-admin' -Groups @('Domain Admins')

        $result = @(Get-DisabledInCriticalGroupFindings -DisabledUsers @($user) -CriticalGroups $critical -BaseRisk High)

        $result[0].Risk | Should -Be 'High'
    }

    It 'returns nothing for an empty list of users' {
        @(Get-DisabledInCriticalGroupFindings -DisabledUsers @() -CriticalGroups $critical -BaseRisk Medium).Count | Should -Be 0
    }

    It 'rejects a base risk that is not allowed' {
        { Get-DisabledInCriticalGroupFindings -DisabledUsers @() -CriticalGroups $critical -BaseRisk 'Critical' } | Should -Throw
    }

    It 'rejects $null as critical groups' {
        { Get-DisabledInCriticalGroupFindings -DisabledUsers @() -CriticalGroups $null -BaseRisk Medium } | Should -Throw
    }
}
