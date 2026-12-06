function Get-BaselineFineGrainedPolicies {
    <#
    .SYNOPSIS
    Reads all fine-grained password policies and the groups they apply to.
    .DESCRIPTION
    Read-only. Returns every fine-grained password policy with an extra property
    Subjects: the names of the users and groups the policy applies to. A failure is
    written to the log.
    .EXAMPLE
    Get-BaselineFineGrainedPolicies
    #>

    [CmdletBinding()]
    [OutputType([PSCustomObject[]])]
    param()

    try {
        $policies = Get-ADFineGrainedPasswordPolicy -Filter * -ErrorAction Stop

        foreach ($policy in $policies) {
            # Who the policy applies to; the cmdlet takes the name of the policy
            $subjects = Get-ADFineGrainedPasswordPolicySubject -Identity $policy.Name -ErrorAction Stop | Select-Object -ExpandProperty SamAccountName

            # Keep all fields of the policy and add the subjects
            $policy | Select-Object *, @{ Name = 'Subjects'; Expression = { @($subjects) } }
        }
    }
    catch {
        Write-BaselineLog -Level Error -TestName 'ScanFineGrainedPolicies' -Message "Could not read fine-grained policies: $($_.Exception.Message)"
        throw "Could not read fine-grained policies: $($_.Exception.Message)"
    }
}
