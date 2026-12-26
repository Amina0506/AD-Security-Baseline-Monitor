BeforeAll {
    # Go up two folders: tests\checks -> tests -> repo root
    $root = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
    . (Join-Path $root 'functions\New-BaselineFinding.ps1')
    . (Join-Path $root 'functions\checks\Get-PasswordPolicyFindings.ps1')

    # Small helper: a fake policy that matches the baseline, with the values you want changed
    function New-TestPolicy {
        param($Overrides = @{})
        $policy = @{
            MinPasswordLength           = 14
            ComplexityEnabled           = $true
            PasswordHistoryCount        = 24
            MaxPasswordAge              = [timespan]::FromDays(42)
            MinPasswordAge              = [timespan]::FromDays(1)
            LockoutThreshold            = 10
            ReversibleEncryptionEnabled = $false
        }
        foreach ($key in $Overrides.Keys) { $policy[$key] = $Overrides[$key] }
        [PSCustomObject]$policy
    }

    # The expected values, the same as DomainPasswordPolicy in the baseline
    $expected = @{
        MinPasswordLength           = 14
        ComplexityEnabled           = $true
        PasswordHistoryCount        = 24
        MaxPasswordAgeDays          = 42
        MinPasswordAgeDays          = 1
        LockoutThreshold            = 10
        ReversibleEncryptionEnabled = $false
    }
}

Describe 'Get-PasswordPolicyFindings' {

    It 'returns nothing when the policy matches the baseline' {
        $policy = New-TestPolicy

        @(Get-PasswordPolicyFindings -Policy $policy -PolicyName 'Domain' -Expected $expected -BaseRisk Medium).Count | Should -Be 0
    }

    It 'does not report settings that are stricter than the baseline' {
        $policy = New-TestPolicy -Overrides @{
            MinPasswordLength    = 16
            PasswordHistoryCount = 30
            MaxPasswordAge       = [timespan]::FromDays(30)
            MinPasswordAge       = [timespan]::FromDays(2)
            LockoutThreshold     = 5
        }

        @(Get-PasswordPolicyFindings -Policy $policy -PolicyName 'Domain' -Expected $expected -BaseRisk Medium).Count | Should -Be 0
    }

    It 'reports a weaker <Setting> and fills the fields' -ForEach @(
        @{ Setting = 'MinPasswordLength'; Overrides = @{ MinPasswordLength = 7 }; Explanation = 'The policy has 7, the baseline expects 14 (AtLeast).' }
        @{ Setting = 'PasswordHistoryCount'; Overrides = @{ PasswordHistoryCount = 5 }; Explanation = 'The policy has 5, the baseline expects 24 (AtLeast).' }
        @{ Setting = 'MinPasswordAgeDays'; Overrides = @{ MinPasswordAge = [timespan]::FromDays(0) }; Explanation = 'The policy has 0, the baseline expects 1 (AtLeast).' }
        @{ Setting = 'MaxPasswordAgeDays'; Overrides = @{ MaxPasswordAge = [timespan]::FromDays(90) }; Explanation = 'The policy has 90, the baseline expects 42 (AtMost).' }
        @{ Setting = 'LockoutThreshold'; Overrides = @{ LockoutThreshold = 50 }; Explanation = 'The policy has 50, the baseline expects 10 (AtMost).' }
        @{ Setting = 'ComplexityEnabled'; Overrides = @{ ComplexityEnabled = $false }; Explanation = 'The policy has False, the baseline expects True (Equal).' }
        @{ Setting = 'ReversibleEncryptionEnabled'; Overrides = @{ ReversibleEncryptionEnabled = $true }; Explanation = 'The policy has True, the baseline expects False (Equal).' }
    ) {
        $policy = New-TestPolicy -Overrides $Overrides

        $result = @(Get-PasswordPolicyFindings -Policy $policy -PolicyName 'Domain' -Expected $expected -BaseRisk Medium)

        $result.Count | Should -Be 1
        $result[0].CheckName   | Should -Be 'PasswordPolicy'
        $result[0].Account     | Should -Be 'Domain'
        $result[0].Setting     | Should -Be $Setting
        $result[0].Risk        | Should -Be 'Medium'
        $result[0].Explanation | Should -Be $Explanation
        $result[0].Evidence    | Should -Be 'Policy: Domain'
    }

    It 'counts 0 as never, which is the weakest value, for MaxPasswordAge and LockoutThreshold' {
        $policy = New-TestPolicy -Overrides @{ MaxPasswordAge = [timespan]::FromDays(0); LockoutThreshold = 0 }

        $result = @(Get-PasswordPolicyFindings -Policy $policy -PolicyName 'Domain' -Expected $expected -BaseRisk Medium)

        $result.Count | Should -Be 2
        ($result | Where-Object Setting -eq 'MaxPasswordAgeDays').Explanation | Should -Be 'The policy has 0, the baseline expects 42 (AtMost).'
        $result.Setting | Should -Contain 'LockoutThreshold'
    }

    It 'does not report 0 when the baseline itself expects 0' {
        $policy = New-TestPolicy -Overrides @{ LockoutThreshold = 0 }

        $result = @(Get-PasswordPolicyFindings -Policy $policy -PolicyName 'Domain' -Expected @{ LockoutThreshold = 0 } -BaseRisk Medium)

        $result.Count | Should -Be 0
    }

    It 'gives one finding per weak setting' {
        $policy = New-TestPolicy -Overrides @{ MinPasswordLength = 7; ComplexityEnabled = $false }

        $result = @(Get-PasswordPolicyFindings -Policy $policy -PolicyName 'Domain' -Expected $expected -BaseRisk Medium)

        $result.Count | Should -Be 2
    }

    It 'skips a setting in the baseline that the function does not know' {
        $policy = New-TestPolicy

        $result = @(Get-PasswordPolicyFindings -Policy $policy -PolicyName 'Domain' -Expected @{ SomethingElse = 1 } -BaseRisk Medium)

        $result.Count | Should -Be 0
    }

    It 'uses the policy name in the finding' {
        $policy = New-TestPolicy -Overrides @{ MinPasswordLength = 7 }

        $result = @(Get-PasswordPolicyFindings -Policy $policy -PolicyName 'IT-Admins-Policy' -Expected $expected -BaseRisk Medium)

        $result[0].Account  | Should -Be 'IT-Admins-Policy'
        $result[0].Evidence | Should -Be 'Policy: IT-Admins-Policy'
    }

    It 'uses the base risk it is given' {
        $policy = New-TestPolicy -Overrides @{ MinPasswordLength = 7 }

        $result = @(Get-PasswordPolicyFindings -Policy $policy -PolicyName 'Domain' -Expected $expected -BaseRisk High)

        $result[0].Risk | Should -Be 'High'
    }

    It 'rejects a base risk that is not allowed' {
        { Get-PasswordPolicyFindings -Policy (New-TestPolicy) -PolicyName 'Domain' -Expected $expected -BaseRisk 'Critical' } | Should -Throw
    }

    It 'rejects an empty policy name' {
        { Get-PasswordPolicyFindings -Policy (New-TestPolicy) -PolicyName '' -Expected $expected -BaseRisk Medium } | Should -Throw
    }

    It 'rejects $null as policy' {
        { Get-PasswordPolicyFindings -Policy $null -PolicyName 'Domain' -Expected $expected -BaseRisk Medium } | Should -Throw
    }
}
