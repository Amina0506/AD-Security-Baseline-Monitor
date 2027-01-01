function Get-PasswordPolicyFindings {
    <#
    .SYNOPSIS
    Finds password policy settings that are weaker than the baseline.
    .DESCRIPTION
    Read-only. Compares one password policy with the expected values from the baseline
    and returns one finding per setting that is weaker. A stricter setting is not reported.
    .PARAMETER Policy
    The policy object, for example from Get-ADDefaultDomainPasswordPolicy.
    .PARAMETER PolicyName
    The name shown in the finding, for example Domain.
    .PARAMETER Expected
    The expected values from the baseline, for example DomainPasswordPolicy.
    .PARAMETER BaseRisk
    The risk level for this check, from RiskLevels in the baseline.
    .EXAMPLE
    Get-PasswordPolicyFindings -Policy (Get-ADDefaultDomainPasswordPolicy) -PolicyName 'Domain' -Expected $baseline.DomainPasswordPolicy -BaseRisk $baseline.RiskLevels.BaseLevel.PasswordPolicy
    #>

    [CmdletBinding()]
    [OutputType([PSCustomObject[]])]
    param(
        # The policy to check, as returned by AD (all its settings)
        [Parameter(Mandatory)]
        [ValidateNotNull()]
        $Policy,

        # The name of that policy as it should appear in the finding (for example Domain)
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$PolicyName,

        # The expected values from the baseline
        [Parameter(Mandatory)]
        [ValidateNotNull()]
        [hashtable]$Expected,

        [Parameter(Mandatory)]
        [ValidateSet('Low', 'Medium', 'High')]
        [string]$BaseRisk
    )

    # The actual values, with the same names and units as the baseline
    $actual = @{
        MinPasswordLength           = $Policy.MinPasswordLength
        ComplexityEnabled           = $Policy.ComplexityEnabled
        PasswordHistoryCount        = $Policy.PasswordHistoryCount
        MaxPasswordAgeDays          = $Policy.MaxPasswordAge.TotalDays
        MinPasswordAgeDays          = $Policy.MinPasswordAge.TotalDays
        LockoutThreshold            = $Policy.LockoutThreshold
        ReversibleEncryptionEnabled = $Policy.ReversibleEncryptionEnabled
    }

    # In which direction a setting is stricter
    # AtLeast = the value must be equal to or higher than the baseline (a higher number is stricter),
    #           for example MinPasswordLength: the baseline wants 14, so 16 is fine but 7 is too weak.
    # AtMost  = the value must be equal to or lower than the baseline (a lower number is stricter),
    #           for example MaxPasswordAgeDays: the baseline wants 42, so 30 is fine but 90 is too weak.
    #           A value of 0 means "never" and counts as the weakest value.
    # Equal   = the value must be exactly the same as the baseline, for settings that are on or off,
    #           for example ComplexityEnabled: the baseline wants $true, so $false is too weak.

    $rules = @{
        MinPasswordLength           = 'AtLeast'
        PasswordHistoryCount        = 'AtLeast'
        MinPasswordAgeDays          = 'AtLeast'
        MaxPasswordAgeDays          = 'AtMost'
        LockoutThreshold            = 'AtMost'
        ComplexityEnabled           = 'Equal'
        ReversibleEncryptionEnabled = 'Equal'
    }


    foreach ($name in $Expected.Keys) {

        # A setting in the baseline that this function does not know is skipped
        if (-not $rules.ContainsKey($name)) {
            continue
        }

        $want = $Expected[$name]
        $have = $actual[$name]

        switch ($rules[$name]) {
            'AtLeast' {
                $weaker = $have -lt $want
            }
            # 0 means "never" for these settings, which is the weakest value
            'AtMost' {
                $weaker = ($have -gt $want) -or ($have -eq 0 -and $want -ne 0)
            }
            'Equal' {
                $weaker = $have -ne $want
            }
        }

        if ($weaker) {

            $findingParams = @{
                CheckName   = 'PasswordPolicy'
                Account     = $PolicyName
                Setting     = $name
                Risk        = $BaseRisk
                Explanation = "The policy has $have, the baseline expects $want ($($rules[$name]))."
                Evidence    = "Policy: $PolicyName"
            }
            New-BaselineFinding @findingParams
        }
    }
}
