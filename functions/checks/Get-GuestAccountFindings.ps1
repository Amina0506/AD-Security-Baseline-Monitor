function Get-GuestAccountFindings {
    <#
    .SYNOPSIS
    Finds out whether the Guest account is enabled.
    .DESCRIPTION
    Read-only. Returns a finding if the Guest account is enabled. Microsoft advises to
    keep it disabled.
    .PARAMETER Guest
    The Guest account, as returned by Get-BaselineGuestAccount.
    .PARAMETER BaseRisk
    The risk level for this check, from RiskLevels in the baseline.
    .EXAMPLE
    Get-GuestAccountFindings -Guest $guest -BaseRisk $baseline.RiskLevels.BaseLevel.GuestAccount
    #>

    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNull()]
        $Guest,

        [Parameter(Mandatory)]
        [ValidateSet('Low', 'Medium', 'High')]
        [string]$BaseRisk
    )

    if ($Guest.Enabled) {
        $findingParams = @{
            CheckName   = 'GuestAccount'
            Account     = $Guest.SamAccountName
            Setting     = 'Guest account is enabled'
            Risk        = $BaseRisk
            Explanation = 'The Guest account allows access without a personal account. It should stay disabled.'
            Evidence    = $Guest.DistinguishedName
        }

            New-BaselineFinding @findingParams
    }

}
