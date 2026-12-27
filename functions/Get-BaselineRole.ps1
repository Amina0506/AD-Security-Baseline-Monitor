function Get-BaselineRole {
    <#
    .SYNOPSIS
    Finds the roles of a user and what those roles allow.
    .DESCRIPTION
    Looks up which role groups from the AccessControl section the user is a member of
    (including nested groups) and combines what those roles allow. Returns an object with
    the user, the roles, the allowed checks ('All' or a list of check names) and whether
    repair mode is allowed. Stops with an error if a role group cannot be read.
    .PARAMETER AccessControl
    The AccessControl section of the baseline.
    .PARAMETER UserName
    The logon name to check. Default: the user who runs the script.
    .EXAMPLE
    Get-BaselineRole -AccessControl $baseline.AccessControl
    #>
    [CmdletBinding()]
    param(
        # The AccessControl section of the baseline
        [Parameter(Mandatory)]
        [ValidateNotNull()]
        [hashtable]$AccessControl,

        # The user to check; default is the user who runs the script
        [ValidateNotNullOrEmpty()]
        [string]$UserName = [Environment]::UserName
    )

    $roles = @()
    $checks = @()
    $repair = $false

    foreach ($roleName in $AccessControl.Keys) {
        $role = $AccessControl[$roleName]

        # Members of the role group, including members of nested groups
        try {
            $members = Get-ADGroupMember -Identity $role.Group -Recursive -ErrorAction Stop
        }
        catch {
            Write-BaselineLog -Level Error -TestName 'AccessControl' -Message "Could not read the group $($role.Group): $($_.Exception.Message)"
            throw "Could not read the group $($role.Group): $($_.Exception.Message)"
        }

        # Is the user a member? Then the permissions of this role count
        if ($members.SamAccountName -contains $UserName) {
            $roles += $roleName

            if ($role.Checks) {
                $checks += $role.Checks
            }

            if ($role.Repair -eq $true) {
                $repair = $true
            }
        }
    }

    [PSCustomObject]@{
        UserName = $UserName
        Roles    = $roles
        Checks   = if ($checks -contains 'All') { @('All') } else { @($checks | Select-Object -Unique) }
        Repair   = $repair
    }
}
