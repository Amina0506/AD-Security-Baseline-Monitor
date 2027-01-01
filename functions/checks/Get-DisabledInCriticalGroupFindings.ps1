function Get-DisabledInCriticalGroupFindings {
    <#
    .SYNOPSIS
    Finds disabled accounts that are still a member of a critical group.
    .DESCRIPTION
    Read-only. Compares the groups of every disabled user with the critical groups from
    the baseline. Only direct memberships are checked.
    .PARAMETER DisabledUsers
    The disabled users, as returned by Get-BaselineDisabledUsers.
    .PARAMETER CriticalGroups
    The CriticalGroups section of the baseline (only the group names are used).
    .PARAMETER BaseRisk
    The risk level for this check, from RiskLevels in the baseline.
    .EXAMPLE
    Get-DisabledInCriticalGroupFindings -DisabledUsers $disabled -CriticalGroups $baseline.CriticalGroups -BaseRisk $baseline.RiskLevels.BaseLevel.DisabledInCriticalGroup
    #>

    [CmdletBinding()]
    [OutputType([PSCustomObject[]])]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [object[]]$DisabledUsers,

        [Parameter(Mandatory)]
        [ValidateNotNull()]
        [hashtable]$CriticalGroups,

        [Parameter(Mandatory)]
        [ValidateSet('Low', 'Medium', 'High')]
        [string]$BaseRisk
    )

    foreach ($user in $DisabledUsers) {
        foreach ($groupDn in $user.MemberOf) {

            # 'CN=Domain Admins,CN=Users,DC=amina,DC=local' -> 'Domain Admins'
            $groupName = ($groupDn -split ',')[0] -replace '^CN=', ''

            if ($groupName -in $CriticalGroups.Keys) {
                 $findingParams = @{
                    CheckName   = 'DisabledInCriticalGroup'
                    Account     = $user.SamAccountName
                    Setting     = "Disabled but member of $groupName"
                    Risk        = $BaseRisk
                    Explanation = "The account is disabled but still a member of $groupName. If someone enables it again, it has those rights immediately."
                    Evidence    = "Direct member of $groupName"
                 }

                    New-BaselineFinding @findingParams
            }
        }
    }
}
