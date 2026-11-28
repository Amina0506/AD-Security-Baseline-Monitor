function Test-BaselineAdConnection {
    <#
    .SYNOPSIS
    Checks that Active Directory can be reached.
    .DESCRIPTION
    Returns $true if the domain can be read, otherwise $false. A failure is written to the log.
    .EXAMPLE
    Test-BaselineAdConnection
    #>

    [CmdletBinding()]
    [OutputType([bool])]
    param()

    try {
        $null = Get-ADDomain -ErrorAction Stop
        return $true
    }
    catch {
        Write-BaselineLog -Level Error -TestName 'AdConnection' -Message "AD not reachable: $($_.Exception.Message)"
        return $false
    }
}
