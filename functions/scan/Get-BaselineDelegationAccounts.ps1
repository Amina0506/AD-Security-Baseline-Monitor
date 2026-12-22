function Get-BaselineDelegationAccounts {
    <#
    .SYNOPSIS
    Reads all users and computers that are trusted for unconstrained delegation.
    .DESCRIPTION
    Read-only. Returns the users and computers with TrustedForDelegation switched on,
    with an extra property ObjectType (user or computer). A failure is written to the log.
    .EXAMPLE
    Get-BaselineDelegationAccounts
    #>

    [CmdletBinding()]
    [OutputType([PSCustomObject[]])]
    param()

    try {
        Get-ADUser -Filter 'TrustedForDelegation -eq $true' -Properties TrustedForDelegation -ErrorAction Stop |
        Select-Object *, @{ Name = 'ObjectType'; Expression = { 'user' } }

        Get-ADComputer -Filter 'TrustedForDelegation -eq $true' -Properties TrustedForDelegation -ErrorAction Stop |
        Select-Object *, @{ Name = 'ObjectType'; Expression = { 'computer' } }
    }
    catch {
        Write-BaselineLog -Level Error -TestName 'ScanDelegation' -Message "Could not read delegation settings: $($_.Exception.Message)"
        throw "Could not read delegation settings: $($_.Exception.Message)"
    }
}
