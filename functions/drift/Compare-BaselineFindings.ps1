function Compare-BaselineFindings {
    <#
    .SYNOPSIS
    Compares the findings of this scan with the previous scan and shows what changed.
    .DESCRIPTION
    Read-only. Reads the newest file in output\history and counts the findings that are new
    (not in the previous scan), resolved (only in the previous scan) and unchanged. Two
    findings are the same when check, account and setting are the same. The result is shown
    as one sentence on screen. Call this before saving the findings of the current scan,
    otherwise the scan is compared with itself.
    .PARAMETER Findings
    The findings of this scan.
    .PARAMETER HistoryPath
    The folder with the saved scans. Defaults to output\history in the repo.
    .EXAMPLE
    Compare-BaselineFindings -Findings $findings
    #>

    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [object[]]$Findings,

        [ValidateNotNullOrEmpty()]
        [string]$HistoryPath = (Join-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) 'output\history')
    )

    # The key that says two findings are the same
    $key = { param($finding) "$($finding.CheckName)|$($finding.Account)|$($finding.Setting)" }

    # The newest saved scan; the name contains the date and time, so sorting on name works
    $previousFile = $null
    if (Test-Path -Path $HistoryPath) {
        $previousFile = Get-ChildItem -Path $HistoryPath -Filter 'findings-*.json' |
        Sort-Object Name | Select-Object -Last 1
    }

    # No earlier scan (this is the first scan): there is nothing to compare with
    if (-not $previousFile) {
        Write-Host "First scan: $(@($Findings).Count) findings, nothing to compare with." -ForegroundColor DarkCyan
        return
    }

    try {
        $previous = @(Get-Content -Path $previousFile.FullName -Raw -ErrorAction Stop | ConvertFrom-Json) |
        Where-Object { $_ }
    }
    catch {
        Write-BaselineLog -Level Error -TestName 'Drift' -Message "Could not read the previous scan $($previousFile.FullName): $($_.Exception.Message)"
        throw "Could not read the previous scan: $($_.Exception.Message)"
    }

    $currentKeys = @($Findings | ForEach-Object { & $key $_ })
    $previousKeys = @($previous | ForEach-Object { & $key $_ })

    $new = @($Findings | Where-Object { (& $key $_) -notin $previousKeys }).Count
    $resolved = @($previous | Where-Object { (& $key $_) -notin $currentKeys }).Count
    $unchanged = @($Findings | Where-Object { (& $key $_) -in $previousKeys }).Count

    Write-Host ("Since the last scan: {0} new, {1} resolved, {2} unchanged." -f $new, $resolved, $unchanged) -ForegroundColor DarkCyan
}
