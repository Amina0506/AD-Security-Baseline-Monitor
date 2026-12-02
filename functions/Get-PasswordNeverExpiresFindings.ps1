function Get-PasswordNeverExpiresFindings {
    <#
    .SYNOPSIS
    Finds accounts whose password never expires.
    .DESCRIPTION
    Read-only. Takes the users from the scan and the documented exceptions from the
    baseline, and returns the users that have "password never expires" switched on and
    are not an exception.
    .PARAMETER Users
    The users, as returned by Get-BaselineUsers.
    .PARAMETER Exceptions
    The PasswordNeverExpiresExceptions section of the baseline.
    .EXAMPLE
    Get-PasswordNeverExpiresFindings -Users $users -Exceptions $baseline.PasswordNeverExpiresExceptions
    #>

    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [object[]]$Users,

        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [object[]]$Exceptions
    )

    # Only the account names of the exceptions
    $exceptionNames = $Exceptions.Account

    $Users | Where-Object {
        $_.PasswordNeverExpires -and $_.SamAccountName -notin $exceptionNames
    }
}
