BeforeAll {
    # Load the real functions
    $root = Split-Path $PSScriptRoot -Parent
    . (Join-Path $root 'functions\Write-BaselineLog.ps1')
    . (Join-Path $root 'functions\Get-BaselineRole.ps1')

    # Empty stand-in, so Get-ADGroupMember can be mocked without AD
    function Get-ADGroupMember {
        [CmdletBinding()]
        param($Identity, [switch]$Recursive)
    }

    function New-TestMember {
        param($Name)
        [PSCustomObject]@{ SamAccountName = $Name }
    }

    # Two roles, like in the baseline
    $config = @{
        Admin    = @{ Group = 'BaselineMonitor-Admins'; Checks = 'All'; Repair = $true }
        Helpdesk = @{ Group = 'BaselineMonitor-Helpdesk'; Checks = @('InactiveAccounts', 'GuestAccount'); Repair = $false }
    }
}

Describe 'Get-BaselineRole' {

    BeforeEach {
        Mock Write-BaselineLog {}
    }

    Context 'with a normal admin group and helpdesk group' {

        BeforeEach {
            # sara is only admin, pedro only helpdesk, tom is in both
            Mock Get-ADGroupMember { New-TestMember 'sara'; New-TestMember 'tom' } -ParameterFilter { $Identity -eq 'BaselineMonitor-Admins' }
            Mock Get-ADGroupMember { New-TestMember 'pedro'; New-TestMember 'tom' } -ParameterFilter { $Identity -eq 'BaselineMonitor-Helpdesk' }
        }

        It 'gives a member of the admin group all checks and repair' {
            $result = Get-BaselineRole -AccessControl $config -UserName 'sara'

            $result.UserName | Should -Be 'sara'
            $result.Roles | Should -Be 'Admin'
            $result.Checks | Should -Be 'All'
            $result.Repair | Should -BeTrue
        }

        It 'gives a member of the helpdesk group only the listed checks and no repair' {
            $result = Get-BaselineRole -AccessControl $config -UserName 'pedro'

            $result.Roles | Should -Be 'Helpdesk'
            @($result.Checks).Count | Should -Be 2
            $result.Checks | Should -Contain 'InactiveAccounts'
            $result.Checks | Should -Contain 'GuestAccount'
            $result.Repair | Should -BeFalse
        }

        It 'gives a user in no group no role, no checks and no repair' {
            $result = Get-BaselineRole -AccessControl $config -UserName 'stranger'

            @($result.Roles).Count | Should -Be 0
            @($result.Checks).Count | Should -Be 0
            $result.Repair | Should -BeFalse
        }

        It 'adds the rights up for a user in both groups' {
            $result = Get-BaselineRole -AccessControl $config -UserName 'tom'

            @($result.Roles).Count | Should -Be 2
            $result.Roles | Should -Contain 'Admin'
            $result.Roles | Should -Contain 'Helpdesk'
            $result.Checks | Should -Be 'All'
            $result.Repair | Should -BeTrue
        }

        It 'reads the members of each group including nested groups' {
            $null = Get-BaselineRole -AccessControl $config -UserName 'sara'

            Should -Invoke Get-ADGroupMember -Times 2 -Exactly -ParameterFilter { $Recursive }
        }
    }

    It 'combines the checks of two roles without duplicates' {
        $two = @{
            RoleA = @{ Group = 'GroupA'; Checks = @('CheckA', 'CheckB'); Repair = $false }
            RoleB = @{ Group = 'GroupB'; Checks = @('CheckB', 'CheckC'); Repair = $false }
        }
        Mock Get-ADGroupMember { New-TestMember 'sara' }

        $result = Get-BaselineRole -AccessControl $two -UserName 'sara'

        (($result.Checks | Sort-Object) -join ',') | Should -Be 'CheckA,CheckB,CheckC'
    }

    It 'uses the user who runs the script when no user name is given' {
        Mock Get-ADGroupMember { New-TestMember ([Environment]::UserName) }

        $result = Get-BaselineRole -AccessControl $config

        $result.UserName | Should -Be ([Environment]::UserName)
        $result.Roles | Should -Contain 'Admin'
    }

    It 'gives no role when the groups are empty' {
        Mock Get-ADGroupMember {}

        $result = Get-BaselineRole -AccessControl $config -UserName 'sara'

        @($result.Roles).Count | Should -Be 0
    }

    It 'gives a role without Checks and Repair no rights' {
        $minimal = @{ Viewer = @{ Group = 'GroupV' } }
        Mock Get-ADGroupMember { New-TestMember 'sara' }

        $result = Get-BaselineRole -AccessControl $minimal -UserName 'sara'

        $result.Roles | Should -Be 'Viewer'
        @($result.Checks).Count | Should -Be 0
        $result.Repair | Should -BeFalse
    }

    It 'throws an error with the reason when a group cannot be read' {
        Mock Get-ADGroupMember { throw 'No such group (fake)' }

        { Get-BaselineRole -AccessControl $config -UserName 'sara' } |
            Should -Throw -ExpectedMessage 'Could not read the group*No such group (fake)'
    }

    It 'logs an error when a group cannot be read' {
        Mock Get-ADGroupMember { throw 'No such group (fake)' }

        try { $null = Get-BaselineRole -AccessControl $config -UserName 'sara' } catch { }

        Should -Invoke Write-BaselineLog -Times 1 -Exactly -ParameterFilter {
            $Level -eq 'Error' -and $TestName -eq 'AccessControl'
        }
    }

    It 'rejects $null as access control' {
        { Get-BaselineRole -AccessControl $null } | Should -Throw
    }

    It 'rejects an empty user name' {
        { Get-BaselineRole -AccessControl $config -UserName '' } | Should -Throw
    }
}
