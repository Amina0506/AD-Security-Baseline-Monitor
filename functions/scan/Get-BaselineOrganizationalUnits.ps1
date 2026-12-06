function Get-BaselineOrganizationalUnits {
    <#
    .SYNOPSIS
    Reads all organizational units (OUs) with their protection setting.
    .DESCRIPTION
    Read-only. Returns every OU in the domain, including whether it is protected
    against accidental deletion. A failure is written to the log.
    .EXAMPLE
    Get-BaselineOrganizationalUnits
    #>

    [CmdletBinding()]
    [OutputType([PSCustomObject[]])]

    param()

    try {
        # ProtectedFromAccidentalDeletion is not returned unless you ask for it
        Get-ADOrganizationalUnit -Filter * -Properties ProtectedFromAccidentalDeletion -ErrorAction Stop
    }
    catch {
        Write-BaselineLog -Level Error -TestName 'ScanOrganizationalUnits' -Message "Could not read OUs: $($_.Exception.Message)"
        throw "Could not read OUs: $($_.Exception.Message)"
    }
}
