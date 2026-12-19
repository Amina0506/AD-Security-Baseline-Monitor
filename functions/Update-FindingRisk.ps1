function Update-FindingRisk {
    <#
    .SYNOPSIS
    Raises the risk level of accounts that appear in more than one check.
    .DESCRIPTION
    Groups the findings per account and counts the different checks that found something
    for that account. Every finding of that account goes up by (number of extra checks x
    EscalationPerExtraFinding) levels, never above High. When a level is raised, a sentence
    is added to the explanation that says from which level, to which level and why.
    .PARAMETER Findings
    The findings, as returned by the checks.
    .PARAMETER EscalationPerExtraFinding
    How many levels each extra check adds, from RiskLevels in the baseline.
    .EXAMPLE
    Update-FindingRisk -Findings $findings -EscalationPerExtraFinding $baseline.RiskLevels.EscalationPerExtraFinding
    #>

    [CmdletBinding()]
    [OutputType([PSCustomObject[]])]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [object[]]$Findings,

        [Parameter(Mandatory)]
        [ValidateRange(0, 2)]
        [int]$EscalationPerExtraFinding
    )

    # The levels are numbered so we can do math with them: Low = 0, Medium = 1, High = 2
    $levels = @('Low', 'Medium', 'High')

    foreach ($group in ($Findings | Group-Object Account)) {

        # The different checks that found something for this account
        $checks = @($group.Group.CheckName | Sort-Object -Unique)
        #
        $extraChecks = $checks.Count - 1

        foreach ($finding in $group.Group) {

            # Work on a copy, so the original finding stays as it was
            $copy = $finding.PSObject.Copy()

            $oldIndex = [array]::IndexOf($levels, $finding.Risk)
            $newIndex = [Math]::Min($oldIndex + ($extraChecks * $EscalationPerExtraFinding), 2)

            # Only when the level really went up, explain why
            if ($newIndex -gt $oldIndex) {
                $otherChecks = $checks | Where-Object { $_ -ne $finding.CheckName }

                $copy.Explanation = "$($finding.Explanation) Risk raised from $($levels[$oldIndex]) to $($levels[$newIndex]) because this account also has findings in: $($otherChecks -join ', ')."
                $copy.Risk = $levels[$newIndex]
            }

            $copy
        }
    }
}
