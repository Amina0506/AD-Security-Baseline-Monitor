BeforeAll {
    # Go up two folders: tests\checks -> tests -> repo root
    $root = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
    . (Join-Path $root 'functions\New-BaselineFinding.ps1')
    . (Join-Path $root 'functions\checks\Get-UnprotectedOuFindings.ps1')

    # Small helper to make a fake OU
    function New-TestOu {
        param($Name, $Protected)
        [PSCustomObject]@{
            Name                            = $Name
            ProtectedFromAccidentalDeletion = $Protected
            DistinguishedName               = "OU=$Name,DC=amina,DC=local"
        }
    }
}

Describe 'Get-UnprotectedOuFindings' {

    It 'reports an OU that is not protected and fills the fields' {
        $ou = New-TestOu -Name 'Workstations' -Protected $false

        $result = @(Get-UnprotectedOuFindings -OrganizationalUnits @($ou) -BaseRisk Low)

        $result.Count | Should -Be 1
        $result[0].CheckName   | Should -Be 'OuProtection'
        $result[0].Account     | Should -Be 'Workstations'
        $result[0].Setting     | Should -Be 'ProtectedFromAccidentalDeletion is off'
        $result[0].Risk        | Should -Be 'Low'
        $result[0].Explanation | Should -Be 'This OU can be deleted by accident, and every object inside it goes with it.'
        $result[0].Evidence    | Should -Be 'OU=Workstations,DC=amina,DC=local'
    }

    It 'does not report an OU that is protected' {
        $ou = New-TestOu -Name 'Gebruikers' -Protected $true

        @(Get-UnprotectedOuFindings -OrganizationalUnits @($ou) -BaseRisk Low).Count | Should -Be 0
    }

    It 'only reports the unprotected OUs from a mixed list' {
        $ous = @(
            New-TestOu -Name 'Gebruikers' -Protected $true
            New-TestOu -Name 'Workstations' -Protected $false
            New-TestOu -Name 'Beheerders' -Protected $true
        )

        $result = @(Get-UnprotectedOuFindings -OrganizationalUnits $ous -BaseRisk Low)

        $result.Count | Should -Be 1
        $result[0].Account | Should -Be 'Workstations'
    }

    It 'uses the base risk it is given' {
        $ou = New-TestOu -Name 'Workstations' -Protected $false

        $result = @(Get-UnprotectedOuFindings -OrganizationalUnits @($ou) -BaseRisk High)

        $result[0].Risk | Should -Be 'High'
    }

    It 'returns nothing for an empty list of OUs' {
        @(Get-UnprotectedOuFindings -OrganizationalUnits @() -BaseRisk Low).Count | Should -Be 0
    }

    It 'rejects a base risk that is not allowed' {
        { Get-UnprotectedOuFindings -OrganizationalUnits @() -BaseRisk 'Critical' } | Should -Throw
    }
}
