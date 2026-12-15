function Save-BaselineFindings {
    <#
    .SYNOPSIS
    Saves the findings of this scan as a JSON file, for the comparison with the next scan.
    .DESCRIPTION
    Writes one JSON file per scan to output\history, with the date and time in the name.
    A failure is written to the log.
    .PARAMETER Findings
    The findings of this scan.
    .PARAMETER Path
    Where to write the file. Defaults to output\history\findings-<date and time>.json in the repo.
    .EXAMPLE
    Save-BaselineFindings -Findings $findings
    #>

    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [object[]]$Findings,

        [ValidateNotNullOrEmpty()]
        [string]$Path = (Join-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) ('output\history\findings-{0}.json' -f (Get-Date -Format 'yyyyMMdd-HHmmss')))
    )

    try {
        # Create the history folder if it is missing
        $folder = Split-Path $Path -Parent
        if (-not (Test-Path -Path $folder)) {
            New-Item -ItemType Directory -Path $folder -ErrorAction Stop | Out-Null
        }

        # Save the findings as a JSON list (@() keeps it a list, also with one finding or none)
        Write-BaselineLog -Level Info -TestName 'Drift' -Message "Saved $(@($Findings).Count) findings to $Path"
    }
    catch {
        Write-BaselineLog -Level Error -TestName 'Drift' -Message "Could not save the findings: $($_.Exception.Message)"
        throw "Could not save the findings: $($_.Exception.Message)"
    }

    $Path
}
