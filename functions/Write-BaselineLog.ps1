function Write-BaselineLog {
    <#
    .SYNOPSIS
    Writes one log entry as a JSON line.
    .DESCRIPTION
    Adds one JSON line to the log file. Creates the output folder if it does not
    exist. A problem with writing only gives a warning, so the tool keeps running.
    .PARAMETER Level
    Info, Warning or Error.
    .PARAMETER TestName
    Name of the check or action the entry belongs to.
    .PARAMETER Message
    What happened.
    .PARAMETER Path
    Log file. Defaults to output\baseline-log.jsonl in the repo.
    .EXAMPLE
    Write-BaselineLog -Level Error -TestName 'CriticalGroups' -Message 'AD not reachable'
    #>
    [CmdletBinding()]
    param(
        # Only these three levels are allowed
        [Parameter(Mandatory)]
        [ValidateSet('Info', 'Warning', 'Error')]
        [string]$Level,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$TestName,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Message,

        # Default: the output folder next to the functions folder
        [string]$Path = (Join-Path (Split-Path $PSScriptRoot -Parent) 'output\baseline-log.jsonl')
    )

    # The five fields from the proposal; time and user are filled in automatically
    $entry = [PSCustomObject]@{
        Timestamp = (Get-Date).ToString('o')
        Level     = $Level
        TestName  = $TestName
        Message   = $Message
        User      = [Environment]::UserName
    }

    try {
        # Create the output folder if it is missing
        $folder = Split-Path $Path -Parent
        if (-not (Test-Path -Path $folder)) {
            New-Item -ItemType Directory -Path $folder -ErrorAction Stop | Out-Null
        }

        # Add one line at the end of the file; old lines stay
                Add-Content -Path $Path -Value ($entry | ConvertTo-Json -Compress) -Encoding utf8 -ErrorAction Stop
    }
    catch {
        # A logging problem must not stop the scan
        Write-Warning "Could not write to the log: $($_.Exception.Message)"
    }
}
