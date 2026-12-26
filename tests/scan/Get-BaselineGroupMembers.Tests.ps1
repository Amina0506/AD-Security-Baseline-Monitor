BeforeAll {
    # Go up two folders: tests\scan -> tests -> repo root
    $root = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
    . (Join-Path $root 'functions\scan\Get-BaselineGroupMembers.ps1')

    # Empty stand-in, so Get-ADGroupMember can be mocked without AD
    function Get-ADGroupMember {
        [CmdletBinding()]
        param($Identity, [switch]$Recursive)
    }
}

Describe 'Get-BaselineGroupMembers' {

    It 'returns one object per member with Group, SamAccountName and MemberType' {
        Mock Get-ADGroupMember {
            [PSCustomObject]@{ SamAccountName = 'Administrator'; objectClass = 'user' }
            [PSCustomObject]@{ SamAccountName = 'IT-Beheerders'; objectClass = 'group' }
        }

        $result = @(Get-BaselineGroupMembers -GroupOfNames 'Domain Admins')

        $result.Count | Should -Be 2
        ($result[0].PSObject.Properties.Name -join ',') | Should -Be 'Group,SamAccountName,MemberType'
        $result | ForEach-Object { $_.Group | Should -Be 'Domain Admins' }
        ($result | Where-Object SamAccountName -eq 'Administrator').MemberType | Should -Be 'user'
        ($result | Where-Object SamAccountName -eq 'IT-Beheerders').MemberType | Should -Be 'group'
    }

    It 'reads every group once and labels members with their own group' {
        Mock Get-ADGroupMember { [PSCustomObject]@{ SamAccountName = 'Administrator'; objectClass = 'user' } } -ParameterFilter { $Identity -eq 'Domain Admins' }
        Mock Get-ADGroupMember { [PSCustomObject]@{ SamAccountName = 'stefan'; objectClass = 'user' } } -ParameterFilter { $Identity -eq 'Enterprise Admins' }

        $result = @(Get-BaselineGroupMembers -GroupOfNames 'Domain Admins', 'Enterprise Admins')

        ($result | Where-Object SamAccountName -eq 'Administrator').Group | Should -Be 'Domain Admins'
        ($result | Where-Object SamAccountName -eq 'stefan').Group | Should -Be 'Enterprise Admins'
        Should -Invoke Get-ADGroupMember -Times 1 -Exactly -ParameterFilter { $Identity -eq 'Domain Admins' }
        Should -Invoke Get-ADGroupMember -Times 1 -Exactly -ParameterFilter { $Identity -eq 'Enterprise Admins' }
    }

    It 'does not unpack nested groups itself' {
        Mock Get-ADGroupMember {}

        $null = Get-BaselineGroupMembers -GroupOfNames 'Domain Admins'

        Should -Invoke Get-ADGroupMember -Times 1 -Exactly -ParameterFilter { -not $Recursive }
    }

    It 'returns nothing for an empty group' {
        Mock Get-ADGroupMember {}

        @(Get-BaselineGroupMembers -GroupOfNames 'Domain Admins').Count | Should -Be 0
    }

    It 'rejects an empty list of groups' {
        { Get-BaselineGroupMembers -GroupOfNames @() } | Should -Throw
    }
}
