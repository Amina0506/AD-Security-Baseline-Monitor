function Get-BaselineGuestAccount {
    <#
    .SYNOPSIS
    Reads the built-in Guest account.
    .DESCRIPTION
    Read-only. The Guest account always has the ID ending in -501, even if it was
    renamed, so it is found by that ID. A failure is written to the log.
    .EXAMPLE
    Get-BaselineGuestAccount
    #>

    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param()

    try {
        $domainSid = (Get-ADDomain -ErrorAction Stop).DomainSID.Value
        Get-ADUser -Identity "$domainSid-501" -ErrorAction Stop
    }
    catch {
        Write-BaselineLog -Level Error -TestName 'ScanGuestAccount' -Message "Could not read the Guest account: $($_.Exception.Message)"
        throw "Could not read the Guest account: $($_.Exception.Message)"
    }
}
