BeforeAll {
    # Go up two folders: tests\checks -> tests -> repo root
    $root = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
    . (Join-Path $root 'functions\New-BaselineFinding.ps1')
    . (Join-Path $root 'functions\checks\Get-InactiveComputerFindings.ps1')

    # Small helper to make a fake computer; $null for LogonDays means never logged on
    function New-TestComputer {
        param($Name = 'PC-01', $Enabled = $true, $LogonDays = 10, $PasswordDays = 20, $CreatedDays = 1000)
        [PSCustomObject]@{
            Name            = $Name
            Enabled         = $Enabled
            LastLogonDate   = if ($null -eq $LogonDays) { $null } else { (Get-Date).AddDays(-$LogonDays) }
            PasswordLastSet = if ($null -eq $PasswordDays) { $null } else { (Get-Date).AddDays(-$PasswordDays) }
            whenCreated     = (Get-Date).AddDays(-$CreatedDays)
        }
    }

    $limits = @{ InactivityDays = 90; PasswordAgeDays = 60 }
}

Describe 'Get-InactiveComputerFindings' {

    It 'returns nothing for a healthy computer' {
        $computer = New-TestComputer

        @(Get-InactiveComputerFindings -Computers @($computer) -ComputerAccounts $limits -BaseRisk Medium).Count | Should -Be 0
    }

    It 'reports a computer that has not logged on for too long' {
        $computer = New-TestComputer -LogonDays 120

        $result = @(Get-InactiveComputerFindings -Computers @($computer) -ComputerAccounts $limits -BaseRisk Medium)

        $result.Count | Should -Be 1
        $result[0].CheckName   | Should -Be 'ComputerAccounts'
        $result[0].Account     | Should -Be 'PC-01'
        $result[0].Setting     | Should -Be 'Inactive computer'
        $result[0].Risk        | Should -Be 'Medium'
        $result[0].Explanation | Should -Be 'No logon for 120 days (limit: 90 days).'
        $result[0].Evidence    | Should -Be 'Computer account'
    }

    It 'reports a computer with an outdated password' {
        $computer = New-TestComputer -PasswordDays 100

        $result = @(Get-InactiveComputerFindings -Computers @($computer) -ComputerAccounts $limits -BaseRisk Medium)

        $result.Count | Should -Be 1
        $result[0].Setting     | Should -Be 'Outdated computer password'
        $result[0].Explanation | Should -Be 'The computer password is 100 days old (limit: 60 days). Computers normally change it every 30 days.'
    }

    It 'gives two findings when both problems apply' {
        $computer = New-TestComputer -LogonDays 120 -PasswordDays 100

        $result = @(Get-InactiveComputerFindings -Computers @($computer) -ComputerAccounts $limits -BaseRisk Medium)

        $result.Count | Should -Be 2
        $result.Setting | Should -Contain 'Inactive computer'
        $result.Setting | Should -Contain 'Outdated computer password'
    }

    It 'skips disabled computers' {
        $computer = New-TestComputer -Enabled $false -LogonDays 500 -PasswordDays 500

        @(Get-InactiveComputerFindings -Computers @($computer) -ComputerAccounts $limits -BaseRisk Medium).Count | Should -Be 0
    }

    It 'counts an old computer that never logged on from its creation' {
        $computer = New-TestComputer -LogonDays $null -CreatedDays 200

        $result = @(Get-InactiveComputerFindings -Computers @($computer) -ComputerAccounts $limits -BaseRisk Medium)

        $result.Count | Should -Be 1
        $result[0].Explanation | Should -Be 'No logon for 200 days (limit: 90 days).'
    }

    It 'does not report a new computer that never logged on' {
        $computer = New-TestComputer -LogonDays $null -CreatedDays 10

        @(Get-InactiveComputerFindings -Computers @($computer) -ComputerAccounts $limits -BaseRisk Medium).Count | Should -Be 0
    }

    It 'counts a password that was never set as very old' {
        $computer = New-TestComputer -PasswordDays $null

        $result = @(Get-InactiveComputerFindings -Computers @($computer) -ComputerAccounts $limits -BaseRisk Medium)

        $result.Count | Should -Be 1
        $result[0].Explanation | Should -BeLike 'The computer password is 99999 days old*'
    }

    It 'uses the base risk it is given' {
        $computer = New-TestComputer -LogonDays 120

        $result = @(Get-InactiveComputerFindings -Computers @($computer) -ComputerAccounts $limits -BaseRisk High)

        $result[0].Risk | Should -Be 'High'
    }

    It 'returns nothing for an empty list of computers' {
        @(Get-InactiveComputerFindings -Computers @() -ComputerAccounts $limits -BaseRisk Medium).Count | Should -Be 0
    }

    It 'rejects a base risk that is not allowed' {
        { Get-InactiveComputerFindings -Computers @() -ComputerAccounts $limits -BaseRisk 'Critical' } | Should -Throw
    }

    It 'rejects $null as computer accounts' {
        { Get-InactiveComputerFindings -Computers @() -ComputerAccounts $null -BaseRisk Medium } | Should -Throw
    }
}
