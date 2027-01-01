function Get-UnprotectedOuFindings {
    <#
    .SYNOPSIS
    Finds OUs that are not protected against accidental deletion.
    .DESCRIPTION
    Read-only. Returns one finding per OU whose ProtectedFromAccidentalDeletion setting
    is off.
    .PARAMETER OrganizationalUnits
    The OUs, as returned by Get-BaselineOrganizationalUnits.
    .PARAMETER BaseRisk
    The risk level for this check, from RiskLevels in the baseline.
    .EXAMPLE
    Get-UnprotectedOuFindings -OrganizationalUnits $ous -BaseRisk $baseline.RiskLevels.BaseLevel.OuProtection
    #>

    [CmdletBinding()]
    [OutputType([PSCustomObject[]])]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [object[]]$OrganizationalUnits,

        [Parameter(Mandatory)]
        [ValidateSet('Low', 'Medium', 'High')]
        [string]$BaseRisk
    )

    $unprotected = $OrganizationalUnits | Where-Object { -not $_.ProtectedFromAccidentalDeletion }

    foreach ($ou in $unprotected) {
        $findingParams = @{
            CheckName   = 'OuProtection'
            Account     = $ou.Name
            Setting     = 'ProtectedFromAccidentalDeletion is off'
            Risk        = $BaseRisk
            Explanation = 'This OU can be deleted by accident, and every object inside it goes with it.'
            Evidence    = $ou.DistinguishedName
        }

        New-BaselineFinding @findingParams
    }

}
