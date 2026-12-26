BeforeAll {
    # Go up two folders: tests\checks -> tests -> repo root
    $root = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
    . (Join-Path $root 'functions\New-BaselineFinding.ps1')
    . (Join-Path $root 'functions\checks\Get-GuestAccountFindings.ps1')

    # Small helper to make a fake Guest account
    function New-TestGuest {
        param($Enabled, $Name = 'Guest')
        [PSCustomObject]@{
            SamAccountName    = $Name
            Enabled           = $Enabled
            DistinguishedName = "CN=$Name,CN=Users,DC=amina,DC=local"
        }
    }
}

Describe 'Get-GuestAccountFindings' {

    It 'reports an enabled Guest account and fills the fields' {
        $guest = New-TestGuest -Enabled $true

        $result = @(Get-GuestAccountFindings -Guest $guest -BaseRisk Medium)

        $result.Count | Should -Be 1
        $result[0].CheckName   | Should -Be 'GuestAccount'
        $result[0].Account     | Should -Be 'Guest'
        $result[0].Setting     | Should -Be 'Guest account is enabled'
        $result[0].Risk        | Should -Be 'Medium'
        $result[0].Explanation | Should -Be 'The Guest account allows access without a personal account. It should stay disabled.'
        $result[0].Evidence    | Should -Be 'CN=Guest,CN=Users,DC=amina,DC=local'
    }

    It 'returns nothing when the Guest account is disabled' {
        $guest = New-TestGuest -Enabled $false

        @(Get-GuestAccountFindings -Guest $guest -BaseRisk Medium).Count | Should -Be 0
    }

    It 'uses the current name of a renamed Guest account' {
        $guest = New-TestGuest -Enabled $true -Name 'Gast'

        $result = @(Get-GuestAccountFindings -Guest $guest -BaseRisk Medium)

        $result[0].Account | Should -Be 'Gast'
    }

    It 'uses the base risk it is given' {
        $guest = New-TestGuest -Enabled $true

        $result = @(Get-GuestAccountFindings -Guest $guest -BaseRisk High)

        $result[0].Risk | Should -Be 'High'
    }

    It 'rejects a base risk that is not allowed' {
        { Get-GuestAccountFindings -Guest (New-TestGuest -Enabled $true) -BaseRisk 'Critical' } | Should -Throw
    }

    It 'rejects $null as the Guest account' {
        { Get-GuestAccountFindings -Guest $null -BaseRisk Medium } | Should -Throw
    }
}
