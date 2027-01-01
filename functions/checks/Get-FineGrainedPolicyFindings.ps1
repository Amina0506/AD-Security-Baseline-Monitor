function Get-FineGrainedPolicyFindings {
    <#
    .SYNOPSIS
    Compares the fine-grained password policies in AD with the baseline.
    .DESCRIPTION
    Read-only. Reports a policy that the baseline expects but AD does not have, a policy
    in AD that the baseline does not know, and a policy that applies to other groups than
    expected. For a policy that exists in both, the settings are compared with
    Get-PasswordPolicyFindings.
    .PARAMETER Policies
    The policies, as returned by Get-BaselineFineGrainedPolicies (with Subjects).
    .PARAMETER Expected
    The FineGrainedPasswordPolicies section of the baseline: policy name -> expected values.
    .PARAMETER BaseRisk
    The risk level for this check, from RiskLevels in the baseline.
    .EXAMPLE
    Get-FineGrainedPolicyFindings -Policies $policies -Expected $baseline.FineGrainedPasswordPolicies -BaseRisk $baseline.RiskLevels.BaseLevel.PasswordPolicy
    #>

    [CmdletBinding()]
    [OutputType([PSCustomObject[]])]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [object[]]$Policies,

        [Parameter(Mandatory)]
        [ValidateNotNull()]
        [hashtable]$Expected,

        [Parameter(Mandatory)]
        [ValidateSet('Low', 'Medium', 'High')]
        [string]$BaseRisk
    )

    # Policies the baseline expects
    foreach ($name in $Expected.Keys) {
        $wanted = $Expected[$name]
        $policy = $Policies | Where-Object { $_.Name -eq $name }

        # The policy does not exist in AD
        if (-not $policy) {
            $findingParams = @{
                CheckName   = 'FineGrainedPolicy'
                Account     = $name
                Setting     = 'Policy missing'
                Risk        = $BaseRisk
                Explanation = 'The baseline expects this policy, but AD does not have it. The accounts it was meant for fall back on a weaker policy.'
                Evidence    = 'Expected in the baseline'
            }

            New-BaselineFinding @findingParams

            continue
        }

        # The settings (length, lockout and so on) of this policy
        Get-PasswordPolicyFindings -Policy $policy -PolicyName $name -Expected $wanted -BaseRisk $BaseRisk

        # Does the policy apply to the right groups?
        $expectedGroups = @($wanted.AppliesTo) # What's expected in the baseline
        $actualGroups = @($policy.Subjects | Where-Object { $_ }) # What's found in AD (empty values dropped)

        # A group the baseline expects, but the policy does not apply to
        foreach ($group in $expectedGroups) {
            if ($group -notin $actualGroups) {
                $findingParams = @{
                    CheckName   = 'FineGrainedPolicy'
                    Account     = $name
                    Setting     = "Does not apply to $group"
                    Risk        = $BaseRisk
                    Explanation = "The baseline expects this policy to apply to $group, but it does not."
                    Evidence    = "Applies to: $($actualGroups -join ', ')"
                }

                New-BaselineFinding @findingParams
            }
        }

        # A group the policy applies to, but the baseline does not expect
        foreach ($group in $actualGroups) {
            if ($group -notin $expectedGroups) {

                $findingParams = @{
                    CheckName   = 'FineGrainedPolicy'
                    Account     = $name
                    Setting     = "Also applies to $group"
                    Risk        = $BaseRisk
                    Explanation = "This policy also applies to $group, which the baseline does not expect."
                    Evidence    = "Expected: $($expectedGroups -join ', ')"
                }
                New-BaselineFinding @findingParams
            }
        }
    }

    # Policies in AD that the baseline does not know
    foreach ($policy in $Policies) {
        if ($policy.Name -notin $Expected.Keys) {
            $findingParams = @{
                CheckName   = 'FineGrainedPolicy'
                Account     = $policy.Name
                Setting     = 'Policy not in baseline'
                Risk        = $BaseRisk
                Explanation = 'AD has a fine-grained policy that the baseline does not know about. It may be weaker than the baseline.'
                Evidence    = "Applies to: $(@($policy.Subjects) -join ', ')"
            }

            New-BaselineFinding @findingParams
        }
    }
}
