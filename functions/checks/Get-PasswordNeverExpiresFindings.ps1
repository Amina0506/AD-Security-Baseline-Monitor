function Get-PasswordNeverExpiresFindings {
    <#
    .SYNOPSIS
    Finds accounts whose password never expires and rates the risk.
    .DESCRIPTION
    Read-only. Takes the users from the scan and the documented exceptions from the
    baseline. For every user with "password never expires" that is not an exception,
    it returns a finding. The risk starts at the base level, rises with the age of the
    password and goes one level higher for privileged accounts.
    .PARAMETER Users
    The users, as returned by Get-BaselineUsers.
    .PARAMETER Exceptions
    The PasswordNeverExpiresExceptions section of the baseline.
    .PARAMETER PasswordAgeDays
    The PasswordAgeDays section of the baseline (Medium and High thresholds in days).
    .PARAMETER BaseRisk
    The base risk level for this check, from RiskLevels in the baseline.
    .EXAMPLE
    Get-PasswordNeverExpiresFindings -Users $users -Exceptions $baseline.PasswordNeverExpiresExceptions -PasswordAgeDays $baseline.PasswordAgeDays -BaseRisk $baseline.RiskLevels.BaseLevel.PasswordNeverExpires
    #>

    [CmdletBinding()]
    [OutputType([PSCustomObject[]])]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [object[]]$Users,

        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [object[]]$Exceptions,

        [Parameter(Mandatory)]
        [ValidateNotNull()]
        [hashtable]$PasswordAgeDays,

        [Parameter(Mandatory)]
        [ValidateSet('Low', 'Medium', 'High')]
        [string]$BaseRisk
    )

    # The levels in order; a level is its position in this list
    $levels = @('Low', 'Medium', 'High')

    # Only the account names of the exceptions
    $exceptionNames = $Exceptions.Account

    $candidates = $Users | Where-Object {
        $_.PasswordNeverExpires -and $_.SamAccountName -notin $exceptionNames
    }

    foreach ($user in $candidates) {

        # Age of the password in days; a password that was never set counts as very old
        if ($null -eq $user.PasswordLastSet) {
            $ageDays = 99999
        }
        else {
            $ageDays = [int]((Get-Date) - $user.PasswordLastSet).TotalDays
        }

        # The levels are numbered so we can do math with them: Low = 0, Medium = 1, High = 2.
        # Find the number of the base level, for example 'Low' becomes 0.
        # (Base level being the default starting level for the check, specified in the config file).
        $index = [array]::IndexOf($levels, $BaseRisk)

        # An old password raises the level: over the Medium threshold = 1, over the High threshold = 2
        if ($ageDays -gt $PasswordAgeDays.High) {
            $ageIndex = 2
        }
        elseif ($ageDays -gt $PasswordAgeDays.Medium) {
            $ageIndex = 1
        }
        else {
            $ageIndex = 0
        }

        # Max takes the highest of the two numbers, so the age can raise the level but never lower it
        $index = [Math]::Max($index, $ageIndex)

        # Privileged accounts are more dangerous when taken over, so they go one level higher.
        if ($user.AccountType -eq 'Privileged') {
            # Min takes the lowest of the two numbers, so the level can never go above 2 (High).
            $index = [Math]::Min($index + 1, 2)
        }

        $findingParams = @{
            CheckName   = 'PasswordNeverExpires'
            Account     = $user.SamAccountName
            Setting     = 'PasswordNeverExpires'
            Risk        = $levels[$index]
            Explanation = "The password never expires and is $ageDays days old."
            Evidence    = "Account type: $($user.AccountType)"
        }
        New-BaselineFinding @findingParams
    }
}
