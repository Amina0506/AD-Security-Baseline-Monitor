function Get-InactiveComputerFindings {
    <#
    .SYNOPSIS
    Finds computer accounts that are inactive or have an outdated password.
    .DESCRIPTION
    Read-only. For every enabled computer it counts the days since the last logon (or since
    creation if it never logged on) and the age of the computer password, and compares
    both with the limits from the baseline.
    .PARAMETER Computers
    The computers, as returned by Get-BaselineComputers.
    .PARAMETER ComputerAccounts
    The ComputerAccounts section of the baseline (InactivityDays and PasswordAgeDays).
    .PARAMETER BaseRisk
    The risk level for this check, from RiskLevels in the baseline.
    .EXAMPLE
    Get-InactiveComputerFindings -Computers $computers -ComputerAccounts $baseline.ComputerAccounts -BaseRisk $baseline.RiskLevels.BaseLevel.ComputerAccounts
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject[]])]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [object[]]$Computers,

        [Parameter(Mandatory)]
        [ValidateNotNull()]
        [hashtable]$ComputerAccounts,

        [Parameter(Mandatory)]
        [ValidateSet('Low', 'Medium', 'High')]
        [string]$BaseRisk
    )

    $enabledComputers = $Computers | Where-Object { $_.Enabled }

    foreach ($computer in $enabledComputers) {

        # Days since the last logon; a computer that never logged on counts from its creation
        if ($null -eq $computer.LastLogonDate) {
            $logonDays = [int]((Get-Date) - $computer.whenCreated).TotalDays
        }
        else {
            $logonDays = [int]((Get-Date) - $computer.LastLogonDate).TotalDays
        }

        # Age of the computer password; a password that was never set counts as very old
        if ($null -eq $computer.PasswordLastSet) {
            $passwordDays = 99999;
        }
        else {
            $passwordDays = [int]((Get-Date) - $computer.PasswordLastSet).TotalDays
        }

        if ($logonDays -gt $ComputerAccounts.InactivityDays) {
            $findingParams = @{
                CheckName   = 'ComputerAccounts'
                Account     = $computer.Name
                Setting     = 'Inactive computer'
                Risk        = $BaseRisk
                Explanation = "No logon for $logonDays days (limit: $($ComputerAccounts.InactivityDays) days)."
                Evidence    = 'Computer account'
            }
            New-BaselineFinding @findingParams
        }

        if ($passwordDays -gt $ComputerAccounts.PasswordAgeDays) {
            $findingParams = @{
                CheckName   = 'ComputerAccounts'
                Account     = $computer.Name
                Setting     = 'Outdated computer password'
                Risk        = $BaseRisk
                Explanation = "The computer password is $passwordDays days old (limit: $($ComputerAccounts.PasswordAgeDays) days). Computers normally change it every 30 days."
                Evidence    = 'Computer account'
            }

            New-BaselineFinding @findingParams
        }
    }
}
