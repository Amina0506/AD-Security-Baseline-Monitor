BeforeAll {
    # Go up two folders: tests\checks -> tests -> repo root
    $root = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
    . (Join-Path $root 'functions\New-BaselineFinding.ps1')
    . (Join-Path $root 'functions\checks\Get-SpnAccountFindings.ps1')

    # Small helper to make a fake user; by default it has an SPN and no extra risk factors
    function New-TestUser {
        param($Name = 'svc-sql', $Spns = @('MSSQLSvc/sql01.amina.local'), $AgeDays = 100, $NeverExpires = $false, $Type = 'Regular')
        [PSCustomObject]@{
            SamAccountName        = $Name
            ServicePrincipalNames = $Spns
            PasswordLastSet       = if ($null -eq $AgeDays) { $null } else { (Get-Date).AddDays(-$AgeDays) }
            PasswordNeverExpires  = $NeverExpires
            AccountType           = $Type
        }
    }

    $ages = @{ Medium = 365; High = 730 }
}

Describe 'Get-SpnAccountFindings' {

    It 'skips users that have no SPN' {
        $none = New-TestUser -Name 'pedro' -Spns @()
        $missing = New-TestUser -Name 'anissa' -Spns $null

        @(Get-SpnAccountFindings -Users @($none, $missing) -PasswordAgeDays $ages -BaseRisk Medium).Count | Should -Be 0
    }

    It 'reports a user with an SPN and fills the fields' {
        $user = New-TestUser

        $result = @(Get-SpnAccountFindings -Users @($user) -PasswordAgeDays $ages -BaseRisk Medium)

        $result.Count | Should -Be 1
        $result[0].CheckName   | Should -Be 'SpnAccounts'
        $result[0].Account     | Should -Be 'svc-sql'
        $result[0].Setting     | Should -Be 'Has a Service Principal Name'
        $result[0].Risk        | Should -Be 'Medium'
        $result[0].Explanation | Should -Be 'The account has an SPN (MSSQLSvc/sql01.amina.local), so anyone in the domain can request a ticket for it and try to crack its password offline.'
        $result[0].Evidence    | Should -Be 'No extra risk factors'
    }

    It 'gives <Expected> for <Age> days, never expires <Never>, type <Type>, base <Base>' -ForEach @(
        @{ Age = 100; Never = $false; Type = 'Regular'; Base = 'Low'; Expected = 'Low'; Evidence = 'No extra risk factors' }
        @{ Age = 100; Never = $false; Type = 'Regular'; Base = 'Medium'; Expected = 'Medium'; Evidence = 'No extra risk factors' }
        @{ Age = 400; Never = $false; Type = 'Regular'; Base = 'Low'; Expected = 'Medium'; Evidence = 'Raised by: password is 400 days old' }
        @{ Age = 400; Never = $false; Type = 'Regular'; Base = 'Medium'; Expected = 'High'; Evidence = 'Raised by: password is 400 days old' }
        @{ Age = 100; Never = $true; Type = 'Regular'; Base = 'Medium'; Expected = 'High'; Evidence = 'Raised by: password never expires' }
        @{ Age = 100; Never = $false; Type = 'Privileged'; Base = 'Medium'; Expected = 'High'; Evidence = 'Raised by: privileged account' }
        @{ Age = 100; Never = $true; Type = 'Privileged'; Base = 'Low'; Expected = 'High'; Evidence = 'Raised by: password never expires, privileged account' }
        @{ Age = 400; Never = $true; Type = 'Privileged'; Base = 'Low'; Expected = 'High'; Evidence = 'Raised by: password is 400 days old, password never expires, privileged account' }
    ) {
        $user = New-TestUser -AgeDays $Age -NeverExpires $Never -Type $Type

        $result = @(Get-SpnAccountFindings -Users @($user) -PasswordAgeDays $ages -BaseRisk $Base)

        $result[0].Risk | Should -Be $Expected
        $result[0].Evidence | Should -Be $Evidence
    }

    It 'counts a password that was never set as very old' {
        $user = New-TestUser -AgeDays $null

        $result = @(Get-SpnAccountFindings -Users @($user) -PasswordAgeDays $ages -BaseRisk Low)

        $result[0].Risk | Should -Be 'Medium'
        $result[0].Evidence | Should -Be 'Raised by: password is 99999 days old'
    }

    It 'shows all SPNs of the account' {
        $user = New-TestUser -Spns @('MSSQLSvc/sql01.amina.local', 'HTTP/web01.amina.local')

        $result = @(Get-SpnAccountFindings -Users @($user) -PasswordAgeDays $ages -BaseRisk Medium)

        $result[0].Explanation | Should -BeLike '*(MSSQLSvc/sql01.amina.local, HTTP/web01.amina.local)*'
    }

    It 'returns nothing for an empty list of users' {
        @(Get-SpnAccountFindings -Users @() -PasswordAgeDays $ages -BaseRisk Medium).Count | Should -Be 0
    }

    It 'rejects a base risk that is not allowed' {
        { Get-SpnAccountFindings -Users @() -PasswordAgeDays $ages -BaseRisk 'Critical' } | Should -Throw
    }

    It 'rejects $null as password age days' {
        { Get-SpnAccountFindings -Users @() -PasswordAgeDays $null -BaseRisk Medium } | Should -Throw
    }
}
