function Get-InactiveAccountFindings {
    <#
    .SYNOPSIS
    Finds enabled accounts that have not logged on for too long.
    .DESCRIPTION
    Read-only. For every enabled user it counts the days since the last logon and
    compares that with the limit for the account type. An account that never logged on
    is judged by the age of the account itself, so a new account is not reported.
    .PARAMETER Users
    The users, as returned by Get-BaselineUsers.
    .PARAMETER InactivityDays
    The InactivityDays section of the baseline: account type -> number of days.
    .PARAMETER BaseRisk
    The risk level for this check, from RiskLevels in the baseline.
    .EXAMPLE
    Get-InactiveAccountFindings -Users $users -InactivityDays $baseline.InactivityDays -BaseRisk $baseline.RiskLevels.BaseLevel.InactiveAccounts
    #>

    [CmdletBinding()]
    [OutputType([PSCustomObject[]])]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [object[]]$Users,

        [Parameter(Mandatory)]
        [ValidateNotNull()]
        [hashtable]$InactivityDays,

        [Parameter(Mandatory)]
        [ValidateSet('Low', 'Medium', 'High')]
        [string]$BaseRisk
    )

    # Only accounts that are still enabled can be a risk
    $enabledUsers = $Users | Where-Object { $_.Enabled }

    foreach ($user in $enabledUsers) {

        # Skip account types that have no limit in the baseline
        if (-not $InactivityDays.ContainsKey($user.AccountType)) {
            continue
        }

        $limit = $InactivityDays[$user.AccountType]

        if ($null -eq $user.LastLogonDate) {
            # Never logged on: count from the day the account was created
            $days = [int]((Get-Date) - $user.whenCreated).TotalDays
            $explanation = "The account was created $days days ago and never logged on (limit for $($user.AccountType): $limit days)."
        }
        else {
            $days = [int]((Get-Date) - $user.LastLogonDate).TotalDays
            $explanation = "No logon for $days days (limit for $($user.AccountType): $limit days)."
        }

        if ($days -gt $limit) {
            $findingParams = @{
                CheckName   = 'InactiveAccounts'
                Account     = $user.SamAccountName
                Setting     = 'Enabled but inactive'
                Risk        = $BaseRisk
                Explanation = $explanation
                Evidence    = "Account type: $($user.AccountType)"
            }
            New-BaselineFinding @findingParams
        }
    }
}
