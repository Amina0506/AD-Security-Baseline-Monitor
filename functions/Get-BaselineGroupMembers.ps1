function Get-BaselineGroupMembers {
    <#
    .SYNOPSIS
    Reads the direct members of the given groups.
    .DESCRIPTION
    Read-only. Returns one object per member with the group, the member and the type
    of the member (user, group or computer). Nested groups are not unpacked here,
    that is done by the check.
    .PARAMETER GroupOfNames
    One or more group names, for example the keys of CriticalGroups in the baseline.
    .EXAMPLE
    Get-BaselineGroupMembers -GroupOfNames $baseline.CriticalGroups.Keys
    #>

    [CmdletBinding()]
    [OutputType([PSCustomObject[]])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string[]]$GroupOfNames
    )

    foreach ($group in $GroupOfNames) {
        # Without -Recursive because a group inside this group is returned as a member itself
        Get-ADGroupMember -Identity $group |
            Select-Object @{ Name = 'Group'; Expression = { $group } },
                          SamAccountName,
                          @{ Name = 'MemberType'; Expression = { $_.objectClass } }
    }
}

