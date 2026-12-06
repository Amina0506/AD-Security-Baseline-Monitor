function Get-BaselineComputers {
    <#
    .SYNOPSIS
    Reads all computer accounts with the properties the checks need.
    .DESCRIPTION
    Read-only. Returns every computer account in the domain.
    .EXAMPLE
    Get-BaselineComputers
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject[]])]
    param()

    # Extra properties the checks need
    # Get-ADComputer does not return these by default
    $properties = @(
        'LastLogonDate', 'PasswordLastSet', 'whenCreated'
    )

        try {
        Get-ADComputer -Filter * -Properties $properties -ErrorAction Stop
    }
    catch {
        Write-BaselineLog -Level Error -TestName 'ScanComputers' -Message "Could not read computers: $($_.Exception.Message)"
        throw "Could not read computers: $($_.Exception.Message)"
    }
}

