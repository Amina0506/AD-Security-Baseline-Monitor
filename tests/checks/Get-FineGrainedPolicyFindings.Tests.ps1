BeforeAll {
    # Go up two folders: tests\checks -> tests -> repo root
    $root = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
    . (Join-Path $root 'functions\New-BaselineFinding.ps1')
    . (Join-Path $root 'functions\checks\Get-PasswordPolicyFindings.ps1')
    . (Join-Path $root 'functions\checks\Get-FineGrainedPolicyFindings.ps1')

    # Small helper to make a fake policy as the scan returns it
    function New-TestPolicy {
        param($Name, $Subjects)
        [PSCustomObject]@{ Name = $Name; Subjects = $Subjects }
    }

    # The baseline expects one policy that applies to one group
    $expected = @{
        'IT-Admins-Policy' = @{ AppliesTo = @('IT-Admins'); MinPasswordLength = 16 }
    }
}

Describe 'Get-FineGrainedPolicyFindings' {

    BeforeEach {
        # The settings check is tested in its own file
        Mock Get-PasswordPolicyFindings {}
    }

    It 'returns nothing when the policy exists and applies to the expected group' {
        $policy = New-TestPolicy -Name 'IT-Admins-Policy' -Subjects @('IT-Admins')

        @(Get-FineGrainedPolicyFindings -Policies @($policy) -Expected $expected -BaseRisk Medium).Count | Should -Be 0
    }

    It 'reports a policy that the baseline expects but AD does not have' {
        $result = @(Get-FineGrainedPolicyFindings -Policies @() -Expected $expected -BaseRisk Medium)

        $result.Count | Should -Be 1
        $result[0].CheckName   | Should -Be 'FineGrainedPolicy'
        $result[0].Account     | Should -Be 'IT-Admins-Policy'
        $result[0].Setting     | Should -Be 'Policy missing'
        $result[0].Risk        | Should -Be 'Medium'
        $result[0].Explanation | Should -Be 'The baseline expects this policy, but AD does not have it. The accounts it was meant for fall back on a weaker policy.'
        $result[0].Evidence    | Should -Be 'Expected in the baseline'
        Should -Invoke Get-PasswordPolicyFindings -Times 0 -Exactly
    }

    It 'reports a policy in AD that the baseline does not know' {
        $policy = New-TestPolicy -Name 'Other-Policy' -Subjects @('Domain Users')

        $result = @(Get-FineGrainedPolicyFindings -Policies @($policy) -Expected @{} -BaseRisk Medium)

        $result.Count | Should -Be 1
        $result[0].Account  | Should -Be 'Other-Policy'
        $result[0].Setting  | Should -Be 'Policy not in baseline'
        $result[0].Evidence | Should -Be 'Applies to: Domain Users'
    }

    It 'reports a group that the policy should apply to but does not' {
        $policy = New-TestPolicy -Name 'IT-Admins-Policy' -Subjects @()

        $result = @(Get-FineGrainedPolicyFindings -Policies @($policy) -Expected $expected -BaseRisk Medium)

        $result.Count | Should -Be 1
        $result[0].Account     | Should -Be 'IT-Admins-Policy'
        $result[0].Setting     | Should -Be 'Does not apply to IT-Admins'
        $result[0].Explanation | Should -Be 'The baseline expects this policy to apply to IT-Admins, but it does not.'
    }

    It 'reports a group that the policy applies to but the baseline does not expect' {
        $policy = New-TestPolicy -Name 'IT-Admins-Policy' -Subjects @('IT-Admins', 'Helpdesk')

        $result = @(Get-FineGrainedPolicyFindings -Policies @($policy) -Expected $expected -BaseRisk Medium)

        $result.Count | Should -Be 1
        $result[0].Setting     | Should -Be 'Also applies to Helpdesk'
        $result[0].Explanation | Should -Be 'This policy also applies to Helpdesk, which the baseline does not expect.'
        $result[0].Evidence    | Should -Be 'Expected: IT-Admins'
    }

    It 'reports both problems when the policy applies to a completely different group' {
        $policy = New-TestPolicy -Name 'IT-Admins-Policy' -Subjects @('Helpdesk')

        $result = @(Get-FineGrainedPolicyFindings -Policies @($policy) -Expected $expected -BaseRisk Medium)

        $result.Count | Should -Be 2
        ($result | Where-Object Setting -eq 'Does not apply to IT-Admins').Evidence | Should -Be 'Applies to: Helpdesk'
        $result.Setting | Should -Contain 'Also applies to Helpdesk'
    }

    It 'compares the settings of a policy that exists with the baseline' {
        $policy = New-TestPolicy -Name 'IT-Admins-Policy' -Subjects @('IT-Admins')

        $null = Get-FineGrainedPolicyFindings -Policies @($policy) -Expected $expected -BaseRisk Medium

        Should -Invoke Get-PasswordPolicyFindings -Times 1 -Exactly -ParameterFilter {
            $PolicyName -eq 'IT-Admins-Policy' -and $BaseRisk -eq 'Medium' -and $Expected.MinPasswordLength -eq 16
        }
    }

    It 'includes the findings of the settings check in its result' {
        Mock Get-PasswordPolicyFindings {
            New-BaselineFinding -CheckName 'PasswordPolicy' -Account 'IT-Admins-Policy' -Setting 'MinPasswordLength' -Risk Medium -Explanation 'x'
        }
        $policy = New-TestPolicy -Name 'IT-Admins-Policy' -Subjects @('IT-Admins')

        $result = @(Get-FineGrainedPolicyFindings -Policies @($policy) -Expected $expected -BaseRisk Medium)

        $result.Count | Should -Be 1
        $result[0].Setting | Should -Be 'MinPasswordLength'
    }

    It 'reports one problem, not two, for a policy without subjects as the scan returns it' {
        # The scan gives $null for Subjects when a policy applies to nobody
        $policy = New-TestPolicy -Name 'IT-Admins-Policy' -Subjects $null

        $result = @(Get-FineGrainedPolicyFindings -Policies @($policy) -Expected $expected -BaseRisk Medium)

        $result.Count | Should -Be 1
        $result[0].Setting | Should -Be 'Does not apply to IT-Admins'
    }

    It 'handles several policies: one missing and one fine' {
        $two = @{
            'IT-Admins-Policy' = @{ AppliesTo = @('IT-Admins'); MinPasswordLength = 16 }
            'Service-Policy'   = @{ AppliesTo = @('Service-Accounts'); MinPasswordLength = 20 }
        }
        $policy = New-TestPolicy -Name 'IT-Admins-Policy' -Subjects @('IT-Admins')

        $result = @(Get-FineGrainedPolicyFindings -Policies @($policy) -Expected $two -BaseRisk Medium)

        $result.Count | Should -Be 1
        $result[0].Account | Should -Be 'Service-Policy'
        $result[0].Setting | Should -Be 'Policy missing'
    }

    It 'uses the base risk it is given' {
        $result = @(Get-FineGrainedPolicyFindings -Policies @() -Expected $expected -BaseRisk High)

        $result[0].Risk | Should -Be 'High'
    }

    It 'returns nothing when there are no policies and none are expected' {
        @(Get-FineGrainedPolicyFindings -Policies @() -Expected @{} -BaseRisk Medium).Count | Should -Be 0
    }

    It 'rejects a base risk that is not allowed' {
        { Get-FineGrainedPolicyFindings -Policies @() -Expected $expected -BaseRisk 'Critical' } | Should -Throw
    }

    It 'rejects $null as expected policies' {
        { Get-FineGrainedPolicyFindings -Policies @() -Expected $null -BaseRisk Medium } | Should -Throw
    }
}
