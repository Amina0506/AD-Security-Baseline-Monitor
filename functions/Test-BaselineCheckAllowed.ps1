function Test-BaselineCheckAllowed {
    <#
    .SYNOPSIS
    Tells whether the role of the user may run a check.
    .DESCRIPTION
    Returns $true when the allowed checks of the user contain 'All' or the name
    of the check, otherwise $false.
    .PARAMETER Access
    The object that Get-BaselineRole returns.
    .PARAMETER CheckName
    The name of the check, as used in the baseline (for example InactiveAccounts).
    .EXAMPLE
    Test-BaselineCheckAllowed -Access $access -CheckName 'GuestAccount'
    #>

    [CmdletBinding()]
    [OutputType([bool])]
    param(
        # What Get-BaselineRole returned
        [Parameter(Mandatory)]
        [ValidateNotNull()]
        [PSCustomObject]$Access,

        # The name of the check
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$CheckName
    )

    ($Access.Checks -contains 'All') -or ($Access.Checks -contains $CheckName)
}
