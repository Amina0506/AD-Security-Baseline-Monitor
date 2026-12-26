BeforeAll {
    # Go up two folders: tests\checks -> tests -> repo root
    $root = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
    . (Join-Path $root 'functions\New-BaselineFinding.ps1')
    . (Join-Path $root 'functions\scan\Get-BaselineGroupMembers.ps1')
    . (Join-Path $root 'functions\checks\Get-CriticalGroupFindings.ps1')

    # Small helper to make a fake group member in one line
    function New-TestMember {
        param($Group, $Name, $Type)
        [PSCustomObject]@{ Group = $Group; SamAccountName = $Name; MemberType = $Type }
    }

    $groups = @{ 'Domain Admins' = @('Administrator') }
}

Describe 'Get-CriticalGroupFindings' {

    It 'returns nothing when all members are on the allowed list' {
        Mock Get-BaselineGroupMembers {
            New-TestMember 'Domain Admins' 'Administrator' 'user'
        }

        @(Get-CriticalGroupFindings -CriticalGroups $groups -Risk High).Count | Should -Be 0
    }

    It 'reports a direct member who is not allowed' {
        Mock Get-BaselineGroupMembers {
            New-TestMember 'Domain Admins' 'Administrator' 'user'
            New-TestMember 'Domain Admins' 'pedro' 'user'
        }

        $result = @(Get-CriticalGroupFindings -CriticalGroups $groups -Risk High)

        $result.Count | Should -Be 1
        $result[0].CheckName   | Should -Be 'CriticalGroups'
        $result[0].Account     | Should -Be 'pedro'
        $result[0].Setting     | Should -Be 'Member of Domain Admins'
        $result[0].Risk        | Should -Be 'High'
        $result[0].Explanation | Should -Be 'This account is not on the allowed list of Domain Admins.'
        $result[0].Evidence    | Should -Be 'Direct member of Domain Admins'
    }

    It 'reports a member of a nested group and shows the route' {
        Mock Get-BaselineGroupMembers { New-TestMember 'Domain Admins' 'IT-Beheerders' 'group' } -ParameterFilter { $GroupOfNames -contains 'Domain Admins' }
        Mock Get-BaselineGroupMembers { New-TestMember 'IT-Beheerders' 'stefan' 'user' } -ParameterFilter { $GroupOfNames -contains 'IT-Beheerders' }

        $result = @(Get-CriticalGroupFindings -CriticalGroups $groups -Risk High)

        # Only the user is reported, not the group itself
        $result.Count | Should -Be 1
        $result[0].Account  | Should -Be 'stefan'
        $result[0].Evidence | Should -Be 'Via: Domain Admins > IT-Beheerders'
    }

    It 'does not report an allowed account inside a nested group' {
        Mock Get-BaselineGroupMembers { New-TestMember 'Domain Admins' 'IT-Beheerders' 'group' } -ParameterFilter { $GroupOfNames -contains 'Domain Admins' }
        Mock Get-BaselineGroupMembers { New-TestMember 'IT-Beheerders' 'Administrator' 'user' } -ParameterFilter { $GroupOfNames -contains 'IT-Beheerders' }

        @(Get-CriticalGroupFindings -CriticalGroups $groups -Risk High).Count | Should -Be 0
    }

    It 'only unpacks one level of nested groups' {
        Mock Get-BaselineGroupMembers { New-TestMember 'Domain Admins' 'IT-Beheerders' 'group' } -ParameterFilter { $GroupOfNames -contains 'Domain Admins' }
        Mock Get-BaselineGroupMembers { New-TestMember 'IT-Beheerders' 'DeepGroup' 'group' } -ParameterFilter { $GroupOfNames -contains 'IT-Beheerders' }
        Mock Get-BaselineGroupMembers { New-TestMember 'DeepGroup' 'hidden' 'user' } -ParameterFilter { $GroupOfNames -contains 'DeepGroup' }

        @(Get-CriticalGroupFindings -CriticalGroups $groups -Risk High).Count | Should -Be 0
        Should -Invoke Get-BaselineGroupMembers -Times 0 -Exactly -ParameterFilter { $GroupOfNames -contains 'DeepGroup' }
    }

    It 'ignores members that are neither a user nor a group' {
        Mock Get-BaselineGroupMembers { New-TestMember 'Domain Admins' 'PC-01$' 'computer' }

        @(Get-CriticalGroupFindings -CriticalGroups $groups -Risk High).Count | Should -Be 0
    }

    It 'uses the risk level <Level> that it is given' -ForEach @(
        @{ Level = 'Low' }
        @{ Level = 'Medium' }
        @{ Level = 'High' }
    ) {
        Mock Get-BaselineGroupMembers { New-TestMember 'Domain Admins' 'pedro' 'user' }

        $result = @(Get-CriticalGroupFindings -CriticalGroups $groups -Risk $Level)

        $result[0].Risk | Should -Be $Level
    }

    It 'checks every critical group' {
        Mock Get-BaselineGroupMembers { New-TestMember 'Domain Admins' 'pedro' 'user' } -ParameterFilter { $GroupOfNames -contains 'Domain Admins' }
        Mock Get-BaselineGroupMembers { New-TestMember 'Schema Admins' 'anissa' 'user' } -ParameterFilter { $GroupOfNames -contains 'Schema Admins' }
        $two = @{ 'Domain Admins' = @('Administrator'); 'Schema Admins' = @('Administrator') }

        $result = @(Get-CriticalGroupFindings -CriticalGroups $two -Risk High)

        $result.Count | Should -Be 2
        ($result | Where-Object Account -eq 'pedro').Setting | Should -Be 'Member of Domain Admins'
        ($result | Where-Object Account -eq 'anissa').Setting | Should -Be 'Member of Schema Admins'
    }

    It 'uses the allowed list of each group separately' {
        # stefan is allowed in Domain Admins but not in Enterprise Admins
        Mock Get-BaselineGroupMembers { New-TestMember 'Domain Admins' 'stefan' 'user' } -ParameterFilter { $GroupOfNames -contains 'Domain Admins' }
        Mock Get-BaselineGroupMembers { New-TestMember 'Enterprise Admins' 'stefan' 'user' } -ParameterFilter { $GroupOfNames -contains 'Enterprise Admins' }
        $lists = @{ 'Domain Admins' = @('Administrator', 'stefan'); 'Enterprise Admins' = @('Administrator') }

        $result = @(Get-CriticalGroupFindings -CriticalGroups $lists -Risk High)

        $result.Count | Should -Be 1
        $result[0].Setting | Should -Be 'Member of Enterprise Admins'
    }

    It 'rejects a risk level that is not allowed' {
        { Get-CriticalGroupFindings -CriticalGroups $groups -Risk 'Critical' } | Should -Throw
    }

    It 'rejects $null as critical groups' {
        { Get-CriticalGroupFindings -CriticalGroups $null -Risk High } | Should -Throw
    }
}
