function Repair-BaselineFinding {
    <#
    .SYNOPSIS
    Automatically repairs the simple findings.
    .DESCRIPTION
    Repairs only these findings:
    - an OU without protection against accidental deletion
    - an enabled Guest account
    - an account with "password not required"
    All other findings are skipped. Supports -WhatIf (show what would happen, change nothing) and
    asks for confirmation before every change. Every change is written to the log.
    .PARAMETER Findings
    The findings of the scan.
    .EXAMPLE
    Repair-BaselineFinding -Findings $findings -WhatIf
    .EXAMPLE
    Repair-BaselineFinding -Findings $findings
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [object[]]$Findings
    )

    # The repairs that are allowed: 'CheckName|Setting' -> what to do and on what
    $repairs = @{
        'OuProtection|ProtectedFromAccidentalDeletion is off' = @{
            Description = 'Turn on protection against accidental deletion'
            Target      = { param($finding) $finding.Evidence }
            Action      = { param($target) Set-ADOrganizationalUnit -Identity $target -ProtectedFromAccidentalDeletion $true -ErrorAction Stop }
        }
        'GuestAccount|Guest account is enabled'               = @{
            Description = 'Disable the Guest account'
            Target      = { param($finding) $finding.Evidence }
            Action      = { param($target) Disable-ADAccount -Identity $target -ErrorAction Stop }
        }
        'UnsafeSettings|PasswordNotRequired'                  = @{
            Description = 'Turn off "password not required"'
            Target      = { param($finding) $finding.Account }
            Action      = { param($target) Set-ADAccountControl -Identity $target -PasswordNotRequired $false -ErrorAction Stop }
        }
    }

    $repairable = 0
    $repaired = 0
    $notRepairable = 0

    foreach ($finding in $Findings) {
        $key = "$($finding.CheckName)|$($finding.Setting)"

        # Is this a finding we are allowed to repair?
        if ($repairs.ContainsKey($key)) {
            $repairable++

            $repair = $repairs[$key]
            $target = & $repair.Target $finding

            # With -WhatIf this only shows the message; otherwise it asks for confirmation
            if ($PSCmdlet.ShouldProcess($target, $repair.Description)) {
                try {
                    & $repair.Action $target
                    $repaired++
                    Write-BaselineLog -Level Info -TestName 'Repair' -Message "$($repair.Description): $target"
                }
                catch {
                    Write-BaselineLog -Level Error -TestName 'Repair' -Message "Could not repair ($($repair.Description)) ${target}: $($_.Exception.Message)"
                    Write-Warning "Could not repair ${target}: $($_.Exception.Message)"
                }
            }
        }
        else {
            $notRepairable++
        }
    }

    Write-Host ''
    Write-Host "Repair: $repairable repairable, $repaired repaired, $notRepairable not repairable automatically." -ForegroundColor DarkCyan
}
