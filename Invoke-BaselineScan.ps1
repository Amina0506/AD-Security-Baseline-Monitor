<#
.SYNOPSIS
Runs all checks against the baseline and collects the findings.
.DESCRIPTION
Loads the functions, reads the baseline, reads the current state from Active Directory
(read-only), runs every check and shows a summary.
.PARAMETER ConfigPath
Path to the baseline .psd1 file. Defaults to config\baseline.psd1 in this repo.
.PARAMETER Repair
Repairs the simple findings automatically after the scan (asks for confirmation).
.PARAMETER WhatIf
Together with -Repair: shows what would be repaired, but changes nothing.
.EXAMPLE
.\Invoke-BaselineScan.ps1
.EXAMPLE
.\Invoke-BaselineScan.ps1 -Repair -WhatIf
.EXAMPLE
.\Invoke-BaselineScan.ps1 -Repair
#>

#Requires -Modules ActiveDirectory

[CmdletBinding()]
param(
    [ValidateNotNullOrEmpty()]
    [string]$ConfigPath = (Join-Path $PSScriptRoot 'config\baseline.psd1'),

    [switch]$Repair,

    [switch]$WhatIf
)

# Load every function (the general ones, the scans and the checks)
Get-ChildItem -Path (Join-Path $PSScriptRoot 'functions') -Recurse -Filter *.ps1 | ForEach-Object { . $_.FullName }

try {
    # Stop early if AD can't be reached
    if (-not (Test-BaselineAdConnection)) {
        throw 'Active Directory is not reachable.'
    }

    $baseline = Import-BaselineConfig -Path $ConfigPath

    # Access control: who is running the script and what may this user do?
    $access = Get-BaselineRole -AccessControl $baseline.AccessControl
    if (-not $access.Roles) {
        Write-BaselineLog -Level Warning -TestName 'AccessControl' -Message "Access denied for $($access.UserName): not a member of any role group"
        throw "Access denied: $($access.UserName) is not a member of any role group."
    }

    if ($Repair -and -not $access.Repair) {
        Write-BaselineLog -Level Warning -TestName 'AccessControl' -Message "Repair denied for $($access.UserName) (role: $($access.Roles -join ', '))"
        throw "Repair is not allowed for the role: $($access.Roles -join ', ')."
    }

    Write-BaselineLog -Level Info -TestName 'AccessControl' -Message "Access granted to $($access.UserName) as $($access.Roles -join ', ')"

    Write-BaselineLog -Level Info -TestName 'Scan' -Message 'Scan started'

    # Scans: read the state of AD once, the checks share the results
    $users       = Get-BaselineUsers -AccountTypes $baseline.AccountTypes
    $computers   = Get-BaselineComputers
    $ous         = Get-BaselineOrganizationalUnits
    $guest       = Get-BaselineGuestAccount
    $disabled    = Get-BaselineDisabledUsers
    $delegation  = Get-BaselineDelegationAccounts
    $policies    = Get-BaselineFineGrainedPolicies
    $domainPolicy = Get-ADDefaultDomainPasswordPolicy

    # Risk: read the risk levels from the baseline
    $base = $baseline.RiskLevels.BaseLevel

    # Checks: only the ones this role may run; everything they return ends up in one list
    $findings = @(
        if (Test-BaselineCheckAllowed -Access $access -CheckName 'CriticalGroups') {            Get-CriticalGroupFindings -CriticalGroups $baseline.CriticalGroups -Risk $base.CriticalGroups }
        if (Test-BaselineCheckAllowed -Access $access -CheckName 'DisabledInCriticalGroup') {   Get-DisabledInCriticalGroupFindings -DisabledUsers $disabled -CriticalGroups $baseline.CriticalGroups -BaseRisk $base.DisabledInCriticalGroup }
        if (Test-BaselineCheckAllowed -Access $access -CheckName 'FineGrainedPolicy') {         Get-FineGrainedPolicyFindings -Policies $policies -Expected $baseline.FineGrainedPasswordPolicies -BaseRisk $base.PasswordPolicy }
        if (Test-BaselineCheckAllowed -Access $access -CheckName 'GuestAccount') {              Get-GuestAccountFindings -Guest $guest -BaseRisk $base.GuestAccount }
        if (Test-BaselineCheckAllowed -Access $access -CheckName 'InactiveAccounts') {          Get-InactiveAccountFindings -Users $users -InactivityDays $baseline.InactivityDays -BaseRisk $base.InactiveAccounts }
        if (Test-BaselineCheckAllowed -Access $access -CheckName 'ComputerAccounts') {          Get-InactiveComputerFindings -Computers $computers -ComputerAccounts $baseline.ComputerAccounts -BaseRisk $base.ComputerAccounts }
        if (Test-BaselineCheckAllowed -Access $access -CheckName 'PasswordNeverExpires') {      Get-PasswordNeverExpiresFindings -Users $users -Exceptions $baseline.PasswordNeverExpiresExceptions -PasswordAgeDays $baseline.PasswordAgeDays -BaseRisk $base.PasswordNeverExpires }
        if (Test-BaselineCheckAllowed -Access $access -CheckName 'PasswordPolicy') {            Get-PasswordPolicyFindings -Policy $domainPolicy -PolicyName 'Domain' -Expected $baseline.DomainPasswordPolicy -BaseRisk $base.PasswordPolicy }
        if (Test-BaselineCheckAllowed -Access $access -CheckName 'SpnAccounts') {               Get-SpnAccountFindings -Users $users -PasswordAgeDays $baseline.PasswordAgeDays -BaseRisk $base.SpnAccounts }
        if (Test-BaselineCheckAllowed -Access $access -CheckName 'UnconstrainedDelegation') {   Get-UnconstrainedDelegationFindings -Accounts $delegation -Exceptions $baseline.UnconstrainedDelegationExceptions -BaseRisk $base.UnconstrainedDelegation }
        if (Test-BaselineCheckAllowed -Access $access -CheckName 'OuProtection') {              Get-UnprotectedOuFindings -OrganizationalUnits $ous -BaseRisk $base.OuProtection }
        if (Test-BaselineCheckAllowed -Access $access -CheckName 'UnsafeSettings') {            Get-UnsafeSettingFindings -Users $users -UnsafeSettings $baseline.UnsafeSettings -BaseRisk $base.UnsafeSettings }
    )

    # Raise the risk of accounts that appear in more than one check
    $findings = @(Update-FindingRisk -Findings $findings -EscalationPerExtraFinding $baseline.RiskLevels.EscalationPerExtraFinding)

    Write-BaselineLog -Level Info -TestName 'Scan' -Message "Scan finished with $($findings.Count) findings"
}
catch {
    Write-BaselineLog -Level Error -TestName 'Scan' -Message "Scan failed: $($_.Exception.Message)"
    throw
}

# Summary on screen
Write-Host ''
$noun = if ($findings.Count -eq 1) {
    'finding'
}
else {
    'findings'
}
Write-Host "Scan finished: $($findings.Count) $noun." -ForegroundColor DarkCyan

# Make risk appear from High to Low
$order = @{ High = 0; Medium = 1; Low = 2 }

$findings | Group-Object Risk | Sort-Object { $order[$_.Name] } | ForEach-Object {
    Write-Host ("  {0}: {1}" -f $_.Name, $_.Count)
}

# Drift: compare with the previous scan first, then save this scan;
# only for a scan with all checks, otherwise it would be compared with a partial scan
Write-Host ''
if ($access.Checks -contains 'All') {
    Compare-BaselineFindings -Findings $findings
    $null = Save-BaselineFindings -Findings $findings
}
else {
    Write-Host 'Drift: skipped, this role does not run all checks.' -ForegroundColor DarkCyan
}

# HTML report in the output folder
$reportPath = Export-BaselineReport -Findings $findings
Write-Host "Report: $reportPath" -ForegroundColor DarkCyan

# Repair mode: only when asked with -Repair; -WhatIf shows the changes without making them
if ($Repair) {
    Write-Host ''
    Repair-BaselineFinding -Findings $findings -WhatIf:$WhatIf
}
elseif ($WhatIf) {
    Write-Warning '-WhatIf has no effect without -Repair.'
}

Write-Host ''
