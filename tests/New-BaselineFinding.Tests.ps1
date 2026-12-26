BeforeAll {
    # Load the real function
    $root = Split-Path $PSScriptRoot -Parent
    . (Join-Path $root 'functions\New-BaselineFinding.ps1')
}

Describe 'New-BaselineFinding' {

    It 'returns an object with exactly the six fields in order' {
        $finding = New-BaselineFinding -CheckName 'PasswordNeverExpires' -Account 'pedro' -Setting 'PasswordNeverExpires' -Risk Low -Explanation 'test'

        $finding | Should -BeOfType [PSCustomObject]
        ($finding.PSObject.Properties.Name -join ',') | Should -Be 'CheckName,Account,Setting,Risk,Explanation,Evidence'
    }

    It 'keeps the values it is given' {
        $finding = New-BaselineFinding -CheckName 'GuestAccount' -Account 'Guest' -Setting 'Guest account is enabled' -Risk Medium -Explanation 'Why it matters' -Evidence 'CN=Guest,CN=Users,DC=amina,DC=local'

        $finding.CheckName   | Should -Be 'GuestAccount'
        $finding.Account     | Should -Be 'Guest'
        $finding.Setting     | Should -Be 'Guest account is enabled'
        $finding.Risk        | Should -Be 'Medium'
        $finding.Explanation | Should -Be 'Why it matters'
        $finding.Evidence    | Should -Be 'CN=Guest,CN=Users,DC=amina,DC=local'
    }

    It 'uses an empty Evidence when none is given' {
        $finding = New-BaselineFinding -CheckName 'a' -Account 'b' -Setting 'c' -Risk Low -Explanation 'd'

        $finding.Evidence | Should -Be ''
    }

    It 'accepts the risk level <Level>' -ForEach @(
        @{ Level = 'Low' }
        @{ Level = 'Medium' }
        @{ Level = 'High' }
    ) {
        $finding = New-BaselineFinding -CheckName 'a' -Account 'b' -Setting 'c' -Risk $Level -Explanation 'd'

        $finding.Risk | Should -Be $Level
    }

    It 'rejects a risk level that is not allowed' {
        { New-BaselineFinding -CheckName 'a' -Account 'b' -Setting 'c' -Risk 'Critical' -Explanation 'd' } |
        Should -Throw
    }

    It 'rejects an empty <Name>' -ForEach @(
        @{ Name = 'CheckName' }
        @{ Name = 'Account' }
        @{ Name = 'Setting' }
        @{ Name = 'Explanation' }
    ) {
        $params = @{ CheckName = 'a'; Account = 'b'; Setting = 'c'; Risk = 'Low'; Explanation = 'd' }
        $params[$Name] = ''

        { New-BaselineFinding @params } | Should -Throw
    }
}
