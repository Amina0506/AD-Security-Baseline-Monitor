function Import-BaselineConfig {
    <#
    .SYNOPSIS
    Reads the baseline config (PSD1).
    .DESCRIPTION
    Checks that the config file exists, reads it with Import-PowerShellDataFile,
    checks that all required sections are present and returns the result as a
    hashtable. Stops with a clear error message if something is wrong.
    .PARAMETER Path
    Path to the baseline .psd1 file.
    .EXAMPLE
    $baseline = Import-BaselineConfig -Path .\config\baseline.psd1
    #>
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        # Path is required and may not be empty
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Path
    )

    # Sections every baseline must contain
    $requiredSections = @(
        'CriticalGroups', 'AccountTypes', 'PasswordNeverExpiresExceptions',
        'PasswordAgeDays', 'InactivityDays', 'UnsafeSettings',
        'DomainPasswordPolicy', 'FineGrainedPasswordPolicies',
        'ComputerAccounts', 'UnconstrainedDelegationExceptions', 'RiskLevels',
        'AccessControl'
    )

    # Stop early with a clear message if the file does not exist
    if (-not (Test-Path -Path $Path -PathType Leaf)) {
        throw "Config file not found: $Path"
    }

    # Read the file; a broken file ends up in the catch block instead of crashing
    try {
        $config = Import-PowerShellDataFile -Path $Path -ErrorAction Stop
    }
    catch {
        throw "Config file could not be read: $($_.Exception.Message)"
    }

    # Collect every required section that is not in the config
    $missing = $requiredSections | Where-Object { -not $config.ContainsKey($_) }
    if ($missing) {
        throw "Config is missing sections: $($missing -join ', ')"
    }

    # Hand the hashtable back to the caller
    return $config
}
