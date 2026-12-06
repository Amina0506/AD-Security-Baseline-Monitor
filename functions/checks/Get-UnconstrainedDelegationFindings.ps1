function Get-UnconstrainedDelegationFindings {
    <#
    .SYNOPSIS
    Finds accounts with unconstrained delegation that are not an exception.
    .DESCRIPTION
    Read-only. Returns a finding for every user or computer with unconstrained delegation
    that is not in the exception list of the baseline (domain controllers have it by default).
    .PARAMETER Accounts
    The accounts, as returned by Get-BaselineDelegationAccounts.
    .PARAMETER Exceptions
    The UnconstrainedDelegationExceptions section of the baseline (names).
    .PARAMETER BaseRisk
    The risk level for this check, from RiskLevels in the baseline.
    .EXAMPLE
    Get-UnconstrainedDelegationFindings -Accounts $delegation -Exceptions $baseline.UnconstrainedDelegationExceptions -BaseRisk $baseline.RiskLevels.BaseLevel.UnconstrainedDelegation
    #>

    [CmdletBinding()]
    [OutputType([PSCustomObject[]])]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [object[]]$Accounts,

        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [string[]]$Exceptions,

        [Parameter(Mandatory)]
        [ValidateSet('Low', 'Medium', 'High')]
        [string]$BaseRisk
    )

    # Domain controllers have unconstrained delegation by default, so accounts in the exception list are skipped.
    # Everything else with this setting is a finding.
    $notAllowed = $Accounts | Where-Object { $_.Name -notin $Exceptions }

    foreach ($account in $notAllowed) {
        New-BaselineFinding -CheckName 'UnconstrainedDelegation' `
            -Account $account.Name `
            -Setting 'Unconstrained delegation' `
            -Risk $BaseRisk `
            -Explanation 'This account can impersonate any user that connects to it. If it is taken over, so is everyone who used it.' `
            -Evidence "Type: $($account.ObjectType)"
    }
}

