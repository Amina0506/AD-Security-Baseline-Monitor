function New-BaselineFinding {
    <#
    .SYNOPSIS
    Creates one finding (a deviation from the baseline).
    .DESCRIPTION
    Every check returns its findings with this function, so all findings have the
    same fields. The report, the risk logic and the drift logging rely on that.
    .PARAMETER CheckName
    The check that found it, for example "CriticalGroups".
    .PARAMETER Account
    The account or object the finding is about.
    .PARAMETER Setting
    What is wrong, for example PasswordNeverExpires.
    .PARAMETER Risk
    Low, Medium or High.
    .PARAMETER Explanation
    Why this is a risk. This is used in the HTML report.
    .PARAMETER Evidence
    Optional extra proof, for example the group that makes someone a member.
    .EXAMPLE
    New-BaselineFinding -CheckName 'PasswordNeverExpires' -Account 'pedro' -Setting 'PasswordNeverExpires' -Risk Low -Explanation 'The password never has to be changed.'
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$CheckName,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Account,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Setting,

        # Only the three levels from the proposal are allowed
        [Parameter(Mandatory)]
        [ValidateSet('Low', 'Medium', 'High')]
        [string]$Risk,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Explanation,

        # Evidence is optional, so there is no Mandatory attribute
        [string]$Evidence = ''
    )

    [PSCustomObject]@{
        CheckName   = $CheckName
        Account     = $Account
        Setting     = $Setting
        Risk        = $Risk
        Explanation = $Explanation
        Evidence    = $Evidence
    }
}
