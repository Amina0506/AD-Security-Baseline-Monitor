BeforeAll {
    # Go up two folders: tests\checks -> tests -> repo root
    $root = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
    . (Join-Path $root 'functions\New-BaselineFinding.ps1')
    . (Join-Path $root 'functions\checks\Get-PasswordNeverExpiresFindings.ps1')

    # Small helper to make a fake user in one line
    function New-TestUser {
        param($Name, $AgeDays, $Type = 'Regular', $NeverExpires = $true)
        [PSCustomObject]@{
            SamAccountName       = $Name
            PasswordNeverExpires = $NeverExpires
            PasswordLastSet      = if ($null -eq $AgeDays) { $null } else { (Get-Date).AddDays(-$AgeDays) }
            AccountType          = $Type
        }
    }

    $ages = @{ Medium = 365; High = 730 }
    $noExceptions = @()
}

Describe 'Get-PasswordNeverExpiresFindings' {

    It 'gives <Expected> for a password of <Age> days, base <Base>, account type <Type>' -ForEach @(
        @{ Age = 100; Base = 'Low'; Type = 'Regular'; Expected = 'Low' }
        @{ Age = 400; Base = 'Low'; Type = 'Regular'; Expected = 'Medium' }
        @{ Age = 800; Base = 'Low'; Type = 'Regular'; Expected = 'High' }
        @{ Age = 100; Base = 'High'; Type = 'Regular'; Expected = 'High' }
        @{ Age = 400; Base = 'Medium'; Type = 'Regular'; Expected = 'Medium' }
        @{ Age = 100; Base = 'Low'; Type = 'Privileged'; Expected = 'Medium' }
        @{ Age = 400; Base = 'Low'; Type = 'Privileged'; Expected = 'High' }
        @{ Age = 800; Base = 'Low'; Type = 'Privileged'; Expected = 'High' }
        @{ Age = 100; Base = 'Low'; Type = 'Service'; Expected = 'Low' }
    ) {
        $user = New-TestUser -Name 'pedro' -AgeDays $Age -Type $Type

        $result = @(Get-PasswordNeverExpiresFindings -Users @($user) -Exceptions $noExceptions -PasswordAgeDays $ages -BaseRisk $Base)

        $result.Count | Should -Be 1
        $result[0].Risk | Should -Be $Expected
    }

    It 'fills the fields of the finding' {
        $user = New-TestUser -Name 'pedro' -AgeDays 100 -Type 'Regular'

        $result = @(Get-PasswordNeverExpiresFindings -Users @($user) -Exceptions $noExceptions -PasswordAgeDays $ages -BaseRisk Low)

        $result[0].CheckName   | Should -Be 'PasswordNeverExpires'
        $result[0].Account     | Should -Be 'pedro'
        $result[0].Setting     | Should -Be 'PasswordNeverExpires'
        $result[0].Explanation | Should -Be 'The password never expires and is 100 days old.'
        $result[0].Evidence    | Should -Be 'Account type: Regular'
    }

    It 'skips users whose password does expire' {
        $user = New-TestUser -Name 'pedro' -AgeDays 400 -NeverExpires $false

        @(Get-PasswordNeverExpiresFindings -Users @($user) -Exceptions $noExceptions -PasswordAgeDays $ages -BaseRisk Low).Count | Should -Be 0
    }

    It 'skips accounts that are a documented exception' {
        $ben = New-TestUser -Name 'ben' -AgeDays 400
        $pedro = New-TestUser -Name 'pedro' -AgeDays 400
        $exceptions = @(@{ Account = 'ben'; Reason = 'Backup service account' })

        $result = @(Get-PasswordNeverExpiresFindings -Users @($ben, $pedro) -Exceptions $exceptions -PasswordAgeDays $ages -BaseRisk Low)

        $result.Count | Should -Be 1
        $result[0].Account | Should -Be 'pedro'
    }

    It 'counts a password that was never set as very old' {
        $user = New-TestUser -Name 'pedro' -AgeDays $null

        $result = @(Get-PasswordNeverExpiresFindings -Users @($user) -Exceptions $noExceptions -PasswordAgeDays $ages -BaseRisk Low)

        $result[0].Risk | Should -Be 'High'
        $result[0].Explanation | Should -Be 'The password never expires and is 99999 days old.'
    }

    It 'returns nothing for an empty list of users' {
        @(Get-PasswordNeverExpiresFindings -Users @() -Exceptions $noExceptions -PasswordAgeDays $ages -BaseRisk Low).Count | Should -Be 0
    }

    It 'rejects a base risk that is not allowed' {
        { Get-PasswordNeverExpiresFindings -Users @() -Exceptions $noExceptions -PasswordAgeDays $ages -BaseRisk 'Critical' } | Should -Throw
    }
}
