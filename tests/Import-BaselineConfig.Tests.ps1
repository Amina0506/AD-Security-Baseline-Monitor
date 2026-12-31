BeforeAll {
    # Load the real function
    $root = Split-Path $PSScriptRoot -Parent
    . (Join-Path $root 'functions\Import-BaselineConfig.ps1')
}

Describe 'Import-BaselineConfig' {

    It 'throws when the config file does not exist' {
        { Import-BaselineConfig -Path (Join-Path $TestDrive 'nothing.psd1') } |
        Should -Throw -ExpectedMessage 'Config file not found*'
    }

    It 'throws when the config file is broken' {
        $path = Join-Path $TestDrive 'broken.psd1'
        Set-Content -Path $path -Value 'this is not a valid psd1 {{{'

        { Import-BaselineConfig -Path $path } |
        Should -Throw -ExpectedMessage 'Config file could not be read*'
    }

    It 'throws and names the missing sections' {
        $path = Join-Path $TestDrive 'incomplete.psd1'
        Set-Content -Path $path -Value '@{ CriticalGroups = @{} }'

        { Import-BaselineConfig -Path $path } |
        Should -Throw -ExpectedMessage 'Config is missing sections:*AccountTypes*'
    }

    It 'returns a hashtable when all sections are present' {
        $path = Join-Path $TestDrive 'complete.psd1'
        Set-Content -Path $path -Value @'
@{
    CriticalGroups = @{}
    AccountTypes = @{}
    PasswordNeverExpiresExceptions = @()
    PasswordAgeDays = @{}
    InactivityDays = @{}
    UnsafeSettings = @()
    DomainPasswordPolicy = @{}
    FineGrainedPasswordPolicies = @{}
    ComputerAccounts = @{}
    UnconstrainedDelegationExceptions = @()
    RiskLevels = @{}
    AccessControl = @{}
}
'@

        $result = Import-BaselineConfig -Path $path

        $result | Should -BeOfType [hashtable]
        $result.Keys.Count | Should -Be 12
    }

    It 'reads the real baseline.psd1 of the project' {
        $result = Import-BaselineConfig -Path (Join-Path $root 'config\baseline.psd1')

        $result.CriticalGroups.Keys | Should -Contain 'Domain Admins'
    }

    It 'rejects an empty path' {
        { Import-BaselineConfig -Path '' } | Should -Throw
    }

    It 'throws when only the AccessControl section is missing' {
        $path = Join-Path $TestDrive 'noaccess.psd1'
        Set-Content -Path $path -Value @'
@{
    CriticalGroups = @{}
    AccountTypes = @{}
    PasswordNeverExpiresExceptions = @()
    PasswordAgeDays = @{}
    InactivityDays = @{}
    UnsafeSettings = @()
    DomainPasswordPolicy = @{}
    FineGrainedPasswordPolicies = @{}
    ComputerAccounts = @{}
    UnconstrainedDelegationExceptions = @()
    RiskLevels = @{}
}
'@

        { Import-BaselineConfig -Path $path } | Should -Throw -ExpectedMessage 'Config is missing sections: AccessControl'
    }
}
