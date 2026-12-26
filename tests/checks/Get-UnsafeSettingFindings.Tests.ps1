BeforeAll {
    # Go up two folders: tests\checks -> tests -> repo root
    $root = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
    . (Join-Path $root 'functions\New-BaselineFinding.ps1')
    . (Join-Path $root 'functions\checks\Get-UnsafeSettingFindings.ps1')

    # Small helper to make a fake user; $Props are the extra settings that are on or off
    function New-TestUser {
        param($Name, $Type = 'Regular', $Props = @{})
        $user = [ordered]@{ SamAccountName = $Name; AccountType = $Type }
        foreach ($key in $Props.Keys) {
            $user[$key] = $Props[$key]
        }
        [PSCustomObject]$user
    }
}

Describe 'Get-UnsafeSettingFindings' {

    It 'reports a user with PasswordNotRequired and fills the fields' {
        $user = New-TestUser -Name 'pedro' -Props @{ PasswordNotRequired = $true }

        $result = @(Get-UnsafeSettingFindings -Users @($user) -UnsafeSettings @('PasswordNotRequired') -BaseRisk Medium)

        $result.Count | Should -Be 1
        $result[0].CheckName   | Should -Be 'UnsafeSettings'
        $result[0].Account     | Should -Be 'pedro'
        $result[0].Setting     | Should -Be 'PasswordNotRequired'
        $result[0].Risk        | Should -Be 'Medium'
        $result[0].Explanation | Should -Be 'The account is allowed to have an empty password.'
        $result[0].Evidence    | Should -Be 'Account type: Regular'
    }

    It 'gives its own explanation for DoesNotRequirePreAuth' {
        $user = New-TestUser -Name 'pedro' -Props @{ DoesNotRequirePreAuth = $true }

        $result = @(Get-UnsafeSettingFindings -Users @($user) -UnsafeSettings @('DoesNotRequirePreAuth') -BaseRisk Medium)

        $result[0].Explanation | Should -BeLike 'Kerberos pre-authentication is off*'
    }

    It 'gives a general explanation for a setting without its own text' {
        $user = New-TestUser -Name 'pedro' -Props @{ TrustedForDelegation = $true }

        $result = @(Get-UnsafeSettingFindings -Users @($user) -UnsafeSettings @('TrustedForDelegation') -BaseRisk Medium)

        $result[0].Explanation | Should -Be 'The setting TrustedForDelegation is switched on, which the baseline does not allow.'
    }

    It 'gives one finding per user and setting' {
        $user = New-TestUser -Name 'pedro' -Props @{ PasswordNotRequired = $true; DoesNotRequirePreAuth = $true }

        $result = @(Get-UnsafeSettingFindings -Users @($user) -UnsafeSettings @('PasswordNotRequired', 'DoesNotRequirePreAuth') -BaseRisk Medium)

        $result.Count | Should -Be 2
        $result.Setting | Should -Contain 'PasswordNotRequired'
        $result.Setting | Should -Contain 'DoesNotRequirePreAuth'
    }

    It 'only checks the settings that are in the list' {
        $user = New-TestUser -Name 'pedro' -Props @{ DoesNotRequirePreAuth = $true }

        @(Get-UnsafeSettingFindings -Users @($user) -UnsafeSettings @('PasswordNotRequired') -BaseRisk Medium).Count | Should -Be 0
    }

    It 'skips a user whose setting is off' {
        $user = New-TestUser -Name 'pedro' -Props @{ PasswordNotRequired = $false }

        @(Get-UnsafeSettingFindings -Users @($user) -UnsafeSettings @('PasswordNotRequired') -BaseRisk Medium).Count | Should -Be 0
    }

    It 'gives <Expected> for account type <Type> with base <Base>' -ForEach @(
        @{ Type = 'Regular'; Base = 'Medium'; Expected = 'Medium' }
        @{ Type = 'Service'; Base = 'Medium'; Expected = 'Medium' }
        @{ Type = 'Privileged'; Base = 'Low'; Expected = 'Medium' }
        @{ Type = 'Privileged'; Base = 'Medium'; Expected = 'High' }
        @{ Type = 'Privileged'; Base = 'High'; Expected = 'High' }
    ) {
        $user = New-TestUser -Name 'acc' -Type $Type -Props @{ PasswordNotRequired = $true }

        $result = @(Get-UnsafeSettingFindings -Users @($user) -UnsafeSettings @('PasswordNotRequired') -BaseRisk $Base)

        $result[0].Risk | Should -Be $Expected
    }

    It 'returns nothing for an empty list of users' {
        @(Get-UnsafeSettingFindings -Users @() -UnsafeSettings @('PasswordNotRequired') -BaseRisk Medium).Count | Should -Be 0
    }

    It 'rejects a base risk that is not allowed' {
        { Get-UnsafeSettingFindings -Users @() -UnsafeSettings @('PasswordNotRequired') -BaseRisk 'Critical' } | Should -Throw
    }
}
