function Get-UnsafeSettingFindings {
    <#
    .SYNOPSIS
    Finds accounts that have an unsafe setting switched on.
    .DESCRIPTION
    Read-only. For every setting in the UnsafeSettings list of the baseline it checks
    every user, and returns one finding per user and setting. Privileged accounts get
    one risk level higher.
    .PARAMETER Users
    The users, as returned by Get-BaselineUsers.
    .PARAMETER UnsafeSettings
    The UnsafeSettings section of the baseline: the names of the settings that must be off.
    .PARAMETER BaseRisk
    The starting risk level for this check, from RiskLevels in the baseline.
    .EXAMPLE
    Get-UnsafeSettingFindings -Users $users -UnsafeSettings $baseline.UnsafeSettings -BaseRisk $baseline.RiskLevels.BaseLevel.UnsafeSettings
    #>

    [CmdletBinding()]
    [OutputType([PSCustomObject[]])]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [object[]]$Users,

        [Parameter(Mandatory)]
        [ValidateNotNull()]
        [string[]]$UnsafeSettings,

        [Parameter(Mandatory)]
        [ValidateSet('Low', 'Medium', 'High')]
        [string]$BaseRisk
    )

    # The levels are numbered so we can do math with them: Low = 0, Medium = 1, High = 2
    $levels = @('Low', 'Medium', 'High')

    # Why each setting is a risk; a setting without text gets a general explanation
    $explanations = @{
        PasswordNotRequired   = 'The account is allowed to have an empty password.'
        DoesNotRequirePreAuth = 'Kerberos pre-authentication is off, so anyone can request data encrypted with this password and try to crack it offline.'
    }

    foreach ($setting in $UnsafeSettings) {

        # $user.$setting reads the property whose name is in $setting
        $affected = $Users | Where-Object { $_.$setting -eq $true }

        foreach ($user in $affected) {

            # Start at the base level; privileged accounts go one level higher, never above High
            $index = [array]::IndexOf($levels, $BaseRisk)
            if ($user.AccountType -eq 'Privileged') {
                $index = [Math]::Min($index + 1, 2)
            }

            if ($explanations.ContainsKey($setting)) {
                $explanation = $explanations[$setting]
            }
            else {
                $explanation = "The setting $setting is switched on, which the baseline does not allow."
            }

            $findingParams = @{
                CheckName   = 'UnsafeSettings'
                Account     = $user.SamAccountName
                Setting     = $setting
                Risk        = $levels[$index]
                Explanation = $explanation
                Evidence    = "Account type: $($user.AccountType)"
            }

            New-BaselineFinding @findingParams
        }
    }
}
