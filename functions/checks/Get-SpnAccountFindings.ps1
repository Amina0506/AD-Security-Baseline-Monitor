function Get-SpnAccountFindings {
    <#
    .SYNOPSIS
    Finds user accounts that have a Service Principal Name (SPN).
    .DESCRIPTION
    Read-only. A user account with an SPN can be attacked with Kerberoasting. The risk
    starts at the base level and goes one level higher for each of these: the password is
    older than the Medium threshold, the password never expires, the account is
    privileged. It never goes above High.
    .PARAMETER Users
    The users, as returned by Get-BaselineUsers.
    .PARAMETER PasswordAgeDays
    The PasswordAgeDays section of the baseline.
    .PARAMETER BaseRisk
    The starting risk level for this check, from RiskLevels in the baseline.
    .EXAMPLE
    Get-SpnAccountFindings -Users $users -PasswordAgeDays $baseline.PasswordAgeDays -BaseRisk $baseline.RiskLevels.BaseLevel.SpnAccounts
    #>

    [CmdletBinding()]
    [OutputType([PSCustomObject[]])]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [object[]]$Users,

        [Parameter(Mandatory)]
        [ValidateNotNull()]
        [hashtable]$PasswordAgeDays,

        [Parameter(Mandatory)]
        [ValidateSet('Low', 'Medium', 'High')]
        [string]$BaseRisk
    )

    # The levels are numbered so we can do math with them: Low = 0, Medium = 1, High = 2
    $levels = @('Low', 'Medium', 'High')

    # Only users that have at least one SPN
    $spnUsers = $Users | Where-Object { $_.ServicePrincipalNames.Count -gt 0 }

    foreach ($user in $spnUsers) {
        $index = [array]::IndexOf($levels, $BaseRisk)
        $factors = @()

        # Age of the password in days; a password that was never set counts as very old
        if ($null -eq $user.PasswordLastSet) {
            $ageDays = 99999
        } else {
            $ageDays = [int]((Get-Date) - $user.PasswordLastSet).TotalDays
        }

        # Each of the three “if” statements increments the count by one if the factor is correct,
        # and stores that value in $factors
        if ($ageDays -gt $PasswordAgeDays.Medium) {
            $index++;
            $factors += "password is $ageDays days old"
        }

        if ($user.PasswordNeverExpires) {
            $index++;
            $factors += 'password never expires'
        }

        if ($user.AccountType -eq 'Privileged') {
            $index++;
            $factors += 'privileged account'
        }

        # Never above High
        $index = [Math]::Min($index, 2)

        if ($factors.Count -gt 0) {
            $evidence = 'Raised by: ' + ($factors -join ', ')
        }
        else {
            $evidence = 'No extra risk factors'
        }

        $findingParams = @{
            CheckName   = 'SpnAccounts'
            Account     = $user.SamAccountName
            Setting     = 'Has a Service Principal Name'
            Risk        = $levels[$index]
            Explanation = "The account has an SPN ($($user.ServicePrincipalNames -join ', ')), so anyone in the domain can request a ticket for it and try to crack its password offline."
            Evidence    = $evidence
        }

        New-BaselineFinding @findingParams
    }
}
