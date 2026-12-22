function Get-BaselineDisabledUsers {
    <#
    .SYNOPSIS
    Reads all disabled user accounts with the groups they are a member of.
    .DESCRIPTION
    Read-only. Returns every disabled user in the domain, with the property MemberOf
    (the groups the account is a direct member of). A failure is written to the log.
    .EXAMPLE
    Get-BaselineDisabledUsers
    #>

    [CmdletBinding()]
    [OutputType([PSCustomObject[]])]
    param()

    try {
        Get-ADUser -Filter 'Enabled -eq $false' -Properties MemberOf -ErrorAction Stop
    }
    catch {
        Write-BaselineLog -Level Error -TestName 'ScanDisabledUsers' -Message "Could not read disabled users: $($_.Exception.Message)"
        throw "Could not read disabled users: $($_.Exception.Message)"
    }
}
