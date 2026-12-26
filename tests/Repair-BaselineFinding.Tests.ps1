BeforeAll {
    # Load the real functions
    $root = Split-Path $PSScriptRoot -Parent
    . (Join-Path $root 'functions\New-BaselineFinding.ps1')
    . (Join-Path $root 'functions\Write-BaselineLog.ps1')
    . (Join-Path $root 'functions\Repair-BaselineFinding.ps1')

    # Empty stand-ins, so the AD cmdlets can be mocked without AD
    function Set-ADOrganizationalUnit { [CmdletBinding()] param($Identity, $ProtectedFromAccidentalDeletion) }
    function Disable-ADAccount { [CmdletBinding()] param($Identity) }
    function Set-ADAccountControl { [CmdletBinding()] param($Identity, $PasswordNotRequired) }

    # Fake findings: three repairable, one not
    $ou = New-BaselineFinding -CheckName 'OuProtection' -Account 'Workstations' -Setting 'ProtectedFromAccidentalDeletion is off' -Risk Low -Explanation 'test' -Evidence 'OU=Workstations,DC=amina,DC=local'
    $guest = New-BaselineFinding -CheckName 'GuestAccount' -Account 'Guest' -Setting 'Guest account is enabled' -Risk Medium -Explanation 'test' -Evidence 'CN=Guest,CN=Users,DC=amina,DC=local'
    $pwd = New-BaselineFinding -CheckName 'UnsafeSettings' -Account 'pedro' -Setting 'PasswordNotRequired' -Risk Medium -Explanation 'test' -Evidence 'Account type: StandardUsers'
    $other = New-BaselineFinding -CheckName 'PasswordNeverExpires' -Account 'pedro' -Setting 'PasswordNeverExpires' -Risk Low -Explanation 'test'
    $findings = @($ou, $guest, $pwd, $other)
}

Describe 'Repair-BaselineFinding' {

    BeforeEach {
        Mock Write-BaselineLog {}
        # The summary line goes to the screen; we catch it to check the numbers
        Mock Write-Host {}
    }

    Context 'when AD works' {

        BeforeEach {
            Mock Set-ADOrganizationalUnit {}
            Mock Disable-ADAccount {}
            Mock Set-ADAccountControl {}
        }

        It 'changes nothing with -WhatIf' {
            Repair-BaselineFinding -Findings $findings -WhatIf

            Should -Invoke Set-ADOrganizationalUnit -Times 0 -Exactly
            Should -Invoke Disable-ADAccount -Times 0 -Exactly
            Should -Invoke Set-ADAccountControl -Times 0 -Exactly
        }

        It 'repairs the three repairable findings on the right targets with the right values' {
            Repair-BaselineFinding -Findings $findings -Confirm:$false

            Should -Invoke Set-ADOrganizationalUnit -Times 1 -Exactly -ParameterFilter {
                $Identity -eq 'OU=Workstations,DC=amina,DC=local' -and $ProtectedFromAccidentalDeletion -eq $true
            }
            Should -Invoke Disable-ADAccount -Times 1 -Exactly -ParameterFilter {
                $Identity -eq 'CN=Guest,CN=Users,DC=amina,DC=local'
            }
            Should -Invoke Set-ADAccountControl -Times 1 -Exactly -ParameterFilter {
                $Identity -eq 'pedro' -and $PasswordNotRequired -eq $false
            }
        }

        It 'writes an info line to the log for every repair' {
            Repair-BaselineFinding -Findings $findings -Confirm:$false

            Should -Invoke Write-BaselineLog -Times 3 -Exactly -ParameterFilter {
                $Level -eq 'Info' -and $TestName -eq 'Repair'
            }
            Should -Invoke Write-BaselineLog -Times 1 -Exactly -ParameterFilter {
                $Message -eq 'Disable the Guest account: CN=Guest,CN=Users,DC=amina,DC=local'
            }
        }

        It 'does not write to the log with -WhatIf' {
            Repair-BaselineFinding -Findings $findings -WhatIf

            Should -Invoke Write-BaselineLog -Times 0 -Exactly
        }

        It 'shows the right numbers after repairing' {
            Repair-BaselineFinding -Findings $findings -Confirm:$false

            Should -Invoke Write-Host -Times 1 -Exactly -ParameterFilter {
                $Object -eq 'Repair: 3 repairable, 3 repaired, 1 not repairable automatically.'
            }
        }

        It 'shows 0 repaired with -WhatIf' {
            Repair-BaselineFinding -Findings $findings -WhatIf

            Should -Invoke Write-Host -Times 1 -Exactly -ParameterFilter {
                $Object -eq 'Repair: 3 repairable, 0 repaired, 1 not repairable automatically.'
            }
        }

        It 'does nothing for an empty list' {
            Repair-BaselineFinding -Findings @() -Confirm:$false

            Should -Invoke Set-ADOrganizationalUnit -Times 0 -Exactly
            Should -Invoke Disable-ADAccount -Times 0 -Exactly
            Should -Invoke Set-ADAccountControl -Times 0 -Exactly
            Should -Invoke Write-Host -Times 1 -Exactly -ParameterFilter {
                $Object -eq 'Repair: 0 repairable, 0 repaired, 0 not repairable automatically.'
            }
        }

        It 'does not repair findings that are not on the list of simple repairs' {
            Repair-BaselineFinding -Findings @($other) -Confirm:$false

            Should -Invoke Set-ADOrganizationalUnit -Times 0 -Exactly
            Should -Invoke Disable-ADAccount -Times 0 -Exactly
            Should -Invoke Set-ADAccountControl -Times 0 -Exactly
            Should -Invoke Write-Host -Times 1 -Exactly -ParameterFilter {
                $Object -eq 'Repair: 0 repairable, 0 repaired, 1 not repairable automatically.'
            }
        }

        It 'only repairs PasswordNotRequired and no other unsafe setting' {
            $preAuth = New-BaselineFinding -CheckName 'UnsafeSettings' -Account 'pedro' -Setting 'DoesNotRequirePreAuth' -Risk Medium -Explanation 'test' -Evidence 'Account type: StandardUsers'

            Repair-BaselineFinding -Findings @($preAuth) -Confirm:$false

            Should -Invoke Set-ADAccountControl -Times 0 -Exactly
        }

        It 'rejects $null as findings' {
            { Repair-BaselineFinding -Findings $null } | Should -Throw
        }
    }

    Context 'when one repair fails' {

        BeforeEach {
            Mock Set-ADOrganizationalUnit {}
            Mock Disable-ADAccount { throw 'Access denied (fake)' }
            Mock Set-ADAccountControl {}
        }

        It 'still repairs the other findings' {
            Repair-BaselineFinding -Findings $findings -Confirm:$false -WarningAction SilentlyContinue

            Should -Invoke Set-ADOrganizationalUnit -Times 1 -Exactly
            Should -Invoke Set-ADAccountControl -Times 1 -Exactly
        }

        It 'gives a warning and logs an error with the reason' {
            Repair-BaselineFinding -Findings $findings -Confirm:$false -WarningVariable warn -WarningAction SilentlyContinue

            "$warn" | Should -BeLike 'Could not repair CN=Guest,CN=Users,DC=amina,DC=local: Access denied (fake)*'
            Should -Invoke Write-BaselineLog -Times 1 -Exactly -ParameterFilter {
                $Level -eq 'Error' -and $TestName -eq 'Repair' -and $Message -like '*Access denied (fake)*'
            }
        }

        It 'counts the failed repair as not repaired' {
            Repair-BaselineFinding -Findings $findings -Confirm:$false -WarningAction SilentlyContinue

            Should -Invoke Write-Host -Times 1 -Exactly -ParameterFilter {
                $Object -eq 'Repair: 3 repairable, 2 repaired, 1 not repairable automatically.'
            }
        }
    }
}
