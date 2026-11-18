function Import-BaselineConfig {
    <#
    .SYNOPSIS
    Reads the baseline config (PSD1).
    .PARAMETER Path
    Path to the baseline .psd1 file.
    #>
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Path
    )

    Write-Verbose "Reading baseline from $Path"
}
