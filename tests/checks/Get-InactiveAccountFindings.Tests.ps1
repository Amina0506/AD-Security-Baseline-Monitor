BeforeAll {
    # Go up two folders: tests\checks -> tests -> repo root
    $root = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
    . (Join-Path $root 'functions\New-BaselineFinding.ps1')
    . (Join-Path $root 'functions\checks\Get-InactiveAccountFindings.ps1')

    # Small helper to make a fake user; $null for LastLogonDays means never logged on
    function New-TestUser {
        param($Name, $Type = 'Regular', $Enabled = $true, $LastLogonDays = 0, $CreatedDays = 1000)
        [PSCustomObject]@{
            SamAccountName = $Name
            AccountType    = $Type
            Enabled        = $Enabled
            LastLogonDate  = if ($null -eq $LastLogonDays) { $null } else { (Get-Date).AddDays(-$LastLogonDays) }
            whenCreated    = (Get-Date).AddDays(-$CreatedDays)
        }
    }

    $limits = @{ Regular = 90; Privileged = 45; Service = 180 }
}

Describe 'Get-InactiveAccountFindings' {

    It 'reports an enabled account that is over the limit and fills the fields' {
        $user = New-TestUser -Name 'pedro' -LastLogonDays 120

        $result = @(Get-InactiveAccountFindings -Users @($user) -InactivityDays $limits -BaseRisk Low)

        $result.Count | Should -Be 1
        $result[0].CheckName   | Should -Be 'InactiveAccounts'
        $result[0].Account     | Should -Be 'pedro'
        $result[0].Setting     | Should -Be 'Enabled but inactive'
        $result[0].Risk        | Should -Be 'Low'
        $result[0].Explanation | Should -Be 'No logon for 120 days (limit for Regular: 90 days).'
        $result[0].Evidence    | Should -Be 'Account type: Regular'
    }

    It 'does not report an account that logged on within the limit' {
        $user = New-TestUser -Name 'pedro' -LastLogonDays 60

        @(Get-InactiveAccountFindings -Users @($user) -InactivityDays $limits -BaseRisk Low).Count | Should -Be 0
    }

    It 'uses the limit of the account type: <Type> after <Days> days is reported: <Reported>' -ForEach @(
        @{ Type = 'Regular'; Days = 100; Reported = $true }
        @{ Type = 'Privileged'; Days = 50; Reported = $true }
        @{ Type = 'Privileged'; Days = 30; Reported = $false }
        @{ Type = 'Service'; Days = 100; Reported = $false }
        @{ Type = 'Service'; Days = 200; Reported = $true }
    ) {
        $user = New-TestUser -Name 'acc' -Type $Type -LastLogonDays $Days

        $result = @(Get-InactiveAccountFindings -Users @($user) -InactivityDays $limits -BaseRisk Low)

        ($result.Count -eq 1) | Should -Be $Reported
    }

    It 'skips disabled accounts' {
        $user = New-TestUser -Name 'pedro' -Enabled $false -LastLogonDays 500

        @(Get-InactiveAccountFindings -Users @($user) -InactivityDays $limits -BaseRisk Low).Count | Should -Be 0
    }

    It 'reports an old account that never logged on, counted from its creation' {
        $user = New-TestUser -Name 'stefan' -LastLogonDays $null -CreatedDays 200

        $result = @(Get-InactiveAccountFindings -Users @($user) -InactivityDays $limits -BaseRisk Low)

        $result.Count | Should -Be 1
        $result[0].Explanation | Should -Be 'The account was created 200 days ago and never logged on (limit for Regular: 90 days).'
    }

    It 'does not report a new account that never logged on' {
        $user = New-TestUser -Name 'stefan' -LastLogonDays $null -CreatedDays 10

        @(Get-InactiveAccountFindings -Users @($user) -InactivityDays $limits -BaseRisk Low).Count | Should -Be 0
    }

    It 'skips an account type that has no limit in the baseline' {
        $user = New-TestUser -Name 'pedro' -Type 'Unknown' -LastLogonDays 500

        @(Get-InactiveAccountFindings -Users @($user) -InactivityDays $limits -BaseRisk Low).Count | Should -Be 0
    }

    It 'uses the base risk it is given' {
        $user = New-TestUser -Name 'pedro' -LastLogonDays 120

        $result = @(Get-InactiveAccountFindings -Users @($user) -InactivityDays $limits -BaseRisk Medium)

        $result[0].Risk | Should -Be 'Medium'
    }

    It 'returns nothing for an empty list of users' {
        @(Get-InactiveAccountFindings -Users @() -InactivityDays $limits -BaseRisk Low).Count | Should -Be 0
    }

    It 'rejects a base risk that is not allowed' {
        { Get-InactiveAccountFindings -Users @() -InactivityDays $limits -BaseRisk 'Critical' } | Should -Throw
    }

    It 'rejects $null as inactivity days' {
        { Get-InactiveAccountFindings -Users @() -InactivityDays $null -BaseRisk Low } | Should -Throw
    }
}
