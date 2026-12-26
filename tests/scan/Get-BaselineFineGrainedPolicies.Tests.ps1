BeforeAll {
    # Go up two folders: tests\scan -> tests -> repo root
    $root = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
    . (Join-Path $root 'functions\Write-BaselineLog.ps1')
    . (Join-Path $root 'functions\scan\Get-BaselineFineGrainedPolicies.ps1')

    # Empty stand-ins, so the AD cmdlets can be mocked without AD
    function Get-ADFineGrainedPasswordPolicy {
        [CmdletBinding()]
        param($Filter)
    }
    function Get-ADFineGrainedPasswordPolicySubject {
        [CmdletBinding()]
        param($Identity)
    }
}

Describe 'Get-BaselineFineGrainedPolicies' {

    BeforeEach {
        Mock Write-BaselineLog {}
    }

    Context 'when AD answers' {

        BeforeEach {
            Mock Get-ADFineGrainedPasswordPolicy {
                [PSCustomObject]@{ Name = 'AdminPolicy'; Precedence = 10 }
                [PSCustomObject]@{ Name = 'ServicePolicy'; Precedence = 20 }
                [PSCustomObject]@{ Name = 'EmptyPolicy'; Precedence = 30 }
            }
            # AdminPolicy has two subjects, ServicePolicy one, EmptyPolicy none
            Mock Get-ADFineGrainedPasswordPolicySubject {
                [PSCustomObject]@{ SamAccountName = 'IT-Beheerders' }
                [PSCustomObject]@{ SamAccountName = 'Domain Admins' }
            } -ParameterFilter { $Identity -eq 'AdminPolicy' }
            Mock Get-ADFineGrainedPasswordPolicySubject {
                [PSCustomObject]@{ SamAccountName = 'svc-backup' }
            } -ParameterFilter { $Identity -eq 'ServicePolicy' }
            Mock Get-ADFineGrainedPasswordPolicySubject {} -ParameterFilter { $Identity -eq 'EmptyPolicy' }
        }

        It 'adds the subjects of each policy' {
            $result = @(Get-BaselineFineGrainedPolicies)

            $result.Count | Should -Be 3
            $admin = $result | Where-Object Name -eq 'AdminPolicy'
            $admin.Subjects | Should -Contain 'IT-Beheerders'
            $admin.Subjects | Should -Contain 'Domain Admins'
            ($result | Where-Object Name -eq 'ServicePolicy').Subjects | Should -Be 'svc-backup'
        }

        It 'keeps the fields of the policy' {
            $result = @(Get-BaselineFineGrainedPolicies)

            ($result | Where-Object Name -eq 'AdminPolicy').Precedence | Should -Be 10
        }

        It 'looks up the subjects by the name of the policy' {
            $null = Get-BaselineFineGrainedPolicies

            Should -Invoke Get-ADFineGrainedPasswordPolicySubject -Times 1 -Exactly -ParameterFilter { $Identity -eq 'AdminPolicy' }
            Should -Invoke Get-ADFineGrainedPasswordPolicySubject -Times 1 -Exactly -ParameterFilter { $Identity -eq 'ServicePolicy' }
            Should -Invoke Get-ADFineGrainedPasswordPolicySubject -Times 1 -Exactly -ParameterFilter { $Identity -eq 'EmptyPolicy' }
        }

        It 'gives the subjects as names, also with one or no subject' {
            $result = @(Get-BaselineFineGrainedPolicies)

            $service = $result | Where-Object Name -eq 'ServicePolicy'
            $empty = $result | Where-Object Name -eq 'EmptyPolicy'
            @($service.Subjects) | Should -Be @('svc-backup')
            @($empty.Subjects).Count | Should -Be 0
        }
    }

    Context 'when AD fails' {

        It 'throws an error with the reason when the policies cannot be read' {
            Mock Get-ADFineGrainedPasswordPolicy { throw 'No access (fake)' }

            { Get-BaselineFineGrainedPolicies } |
            Should -Throw -ExpectedMessage 'Could not read fine-grained policies: No access (fake)'
        }

        It 'throws an error with the reason when the subjects cannot be read' {
            Mock Get-ADFineGrainedPasswordPolicy { [PSCustomObject]@{ Name = 'AdminPolicy' } }
            Mock Get-ADFineGrainedPasswordPolicySubject { throw 'No access (fake)' }

            { Get-BaselineFineGrainedPolicies } |
            Should -Throw -ExpectedMessage 'Could not read fine-grained policies: No access (fake)'
        }

        It 'logs an error' {
            Mock Get-ADFineGrainedPasswordPolicy { throw 'No access (fake)' }

            try { $null = Get-BaselineFineGrainedPolicies } catch { }

            Should -Invoke Write-BaselineLog -Times 1 -Exactly -ParameterFilter {
                $Level -eq 'Error' -and $TestName -eq 'ScanFineGrainedPolicies'
            }
        }
    }

    It 'returns nothing and asks for no subjects when there are no policies' {
        Mock Get-ADFineGrainedPasswordPolicy {}
        Mock Get-ADFineGrainedPasswordPolicySubject {}

        @(Get-BaselineFineGrainedPolicies).Count | Should -Be 0
        Should -Invoke Get-ADFineGrainedPasswordPolicySubject -Times 0 -Exactly
    }
}
