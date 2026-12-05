function Get-BaselineUsers {
    <#
    .SYNOPSIS
    Reads all users from the OUs in the baseline, with the properties the checks need.
    .DESCRIPTION
    Read-only. Loops over the account types from the baseline (AccountTypes), reads the
    users in each OU and adds the account type to every user.
    .PARAMETER AccountTypes
    The AccountTypes section of the baseline: account type -> OU.
    .EXAMPLE
    Get-BaselineUsers -AccountTypes $baseline.AccountTypes
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject[]])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNull()]
        [hashtable]$AccountTypes
    )

    # Extra properties the checks need
    # Get-ADUser does not return these by default
    $properties = @(
        'PasswordNeverExpires', 'PasswordLastSet', 'LastLogonDate',
        'lastLogonTimestamp', 'whenCreated',
        'PasswordNotRequired', 'DoesNotRequirePreAuth',
        'ServicePrincipalNames'
    )

        foreach ($type in $AccountTypes.Keys) {
        try {
            # Read-only: only Get-ADUser, nothing is changed in AD
            Get-ADUser -Filter * -SearchBase $AccountTypes[$type] -Properties $properties -ErrorAction Stop |
                Select-Object *, @{ Name = 'AccountType'; Expression = { $type } }
        }
        catch {
            Write-BaselineLog -Level Error -TestName 'ScanUsers' -Message "Could not read $type users from $($AccountTypes[$type]): $($_.Exception.Message)"
            throw "Could not read $type users from $($AccountTypes[$type]): $($_.Exception.Message)"
        }
    }
}
