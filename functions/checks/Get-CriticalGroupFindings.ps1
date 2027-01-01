function Get-CriticalGroupFindings {
    <#
    .SYNOPSIS
    Finds users in critical groups who are not on the allowed list.
    .DESCRIPTION
    Read-only. Compares the direct members of every critical group, and the members of
    groups inside it (one level), with the allowed list from the baseline. Returns one
    finding per user that is not allowed. Groups nested deeper are not unpacked.
    .PARAMETER CriticalGroups
    The CriticalGroups section of the baseline: group name -> allowed accounts.
    .PARAMETER Risk
    The risk level for this check, from RiskLevels in the baseline.
    .EXAMPLE
    Get-CriticalGroupFindings -CriticalGroups $baseline.CriticalGroups -Risk $baseline.RiskLevels.BaseLevel.CriticalGroups
    #>

    [CmdletBinding()]
    [OutputType([PSCustomObject[]])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNull()]
        [hashtable]$CriticalGroups,

        [Parameter(Mandatory)]
        [ValidateSet('Low', 'Medium', 'High')]
        [string]$Risk
    )

    foreach ($groupName in $CriticalGroups.Keys) {
        $allowed = $CriticalGroups[$groupName]
        $members = Get-BaselineGroupMembers -GroupOfNames $groupName

        foreach ($member in $members) {

            # A user directly in the critical group
            if ($member.MemberType -eq 'user' -and $member.SamAccountName -notin $allowed) {
                $findingParams = @{
                    CheckName   = 'CriticalGroups'
                    Account     = $member.SamAccountName
                    Setting     = "Member of $groupName"
                    Risk        = $Risk
                    Explanation = "This account is not on the allowed list of $groupName."
                    Evidence    = "Direct member of $groupName"
                }
                New-BaselineFinding @findingParams
            }

            # A group inside the critical group: look at its members too
            elseif ($member.MemberType -eq 'group') {
                $nestedMembers = Get-BaselineGroupMembers -GroupOfNames $member.SamAccountName

                foreach ($nested in $nestedMembers) {
                    if ($nested.MemberType -eq 'user' -and $nested.SamAccountName -notin $allowed) {
                        $findingParams = @{
                            CheckName   = 'CriticalGroups'
                            Account     = $nested.SamAccountName
                            Setting     = "Member of $groupName"
                            Risk        = $Risk
                            Explanation = "This account is not on the allowed list of $groupName."
                            Evidence    = "Via: $groupName > $($member.SamAccountName)"
                        }
                        New-BaselineFinding @findingParams
                    }
                }
            }
        }
    }
}
