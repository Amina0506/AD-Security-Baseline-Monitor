BeforeAll {
    # Load the real functions
    $root = Split-Path $PSScriptRoot -Parent
    . (Join-Path $root 'functions\New-BaselineFinding.ps1')
    . (Join-Path $root 'functions\Update-FindingRisk.ps1')

    # Small helper to make a fake finding in one line
    function New-TestFinding {
        param($Check, $Account, $Risk)
        New-BaselineFinding -CheckName $Check -Account $Account -Setting 's' -Risk $Risk -Explanation "Explanation $Check."
    }
}

Describe 'Update-FindingRisk' {

    It 'does not change an account that has findings in only one check' {
        $finding = New-TestFinding -Check 'CheckA' -Account 'pedro' -Risk Low

        $result = @(Update-FindingRisk -Findings @($finding) -EscalationPerExtraFinding 1)

        $result.Risk | Should -Be 'Low'
        $result.Explanation | Should -Be 'Explanation CheckA.'
    }

    It 'raises both findings one level when an account has two different checks' {
        $a = New-TestFinding -Check 'CheckA' -Account 'pedro' -Risk Low
        $b = New-TestFinding -Check 'CheckB' -Account 'pedro' -Risk Low

        $result = @(Update-FindingRisk -Findings @($a, $b) -EscalationPerExtraFinding 1)

        $resultA = $result | Where-Object CheckName -eq 'CheckA'
        $resultB = $result | Where-Object CheckName -eq 'CheckB'
        $resultA.Risk | Should -Be 'Medium'
        $resultB.Risk | Should -Be 'Medium'
        $resultA.Explanation | Should -Be 'Explanation CheckA. Risk raised from Low to Medium because this account also has findings in: CheckB.'
        $resultB.Explanation | Should -Be 'Explanation CheckB. Risk raised from Low to Medium because this account also has findings in: CheckA.'
    }

    It 'never goes above High and leaves a High finding as it was' {
        $high = New-TestFinding -Check 'CheckA' -Account 'pedro' -Risk High
        $medium = New-TestFinding -Check 'CheckB' -Account 'pedro' -Risk Medium

        $result = @(Update-FindingRisk -Findings @($high, $medium) -EscalationPerExtraFinding 1)

        $resultHigh = $result | Where-Object CheckName -eq 'CheckA'
        $resultMedium = $result | Where-Object CheckName -eq 'CheckB'
        $resultHigh.Risk | Should -Be 'High'
        $resultHigh.Explanation | Should -Be 'Explanation CheckA.'
        $resultMedium.Risk | Should -Be 'High'
        $resultMedium.Explanation | Should -BeLike '*Risk raised from Medium to High*'
    }

    It 'raises more when there are three different checks' {
        $a = New-TestFinding -Check 'CheckA' -Account 'pedro' -Risk Low
        $b = New-TestFinding -Check 'CheckB' -Account 'pedro' -Risk Medium
        $c = New-TestFinding -Check 'CheckC' -Account 'pedro' -Risk High

        $result = @(Update-FindingRisk -Findings @($a, $b, $c) -EscalationPerExtraFinding 1)

        $result | ForEach-Object { $_.Risk | Should -Be 'High' }
        ($result | Where-Object CheckName -eq 'CheckA').Explanation |
        Should -Be 'Explanation CheckA. Risk raised from Low to High because this account also has findings in: CheckB, CheckC.'
    }

    It 'changes nothing when EscalationPerExtraFinding is 0' {
        $a = New-TestFinding -Check 'CheckA' -Account 'pedro' -Risk Low
        $b = New-TestFinding -Check 'CheckB' -Account 'pedro' -Risk Low

        $result = @(Update-FindingRisk -Findings @($a, $b) -EscalationPerExtraFinding 0)

        $result | ForEach-Object { $_.Risk | Should -Be 'Low' }
    }

    It 'raises two levels per extra check when EscalationPerExtraFinding is 2' {
        $a = New-TestFinding -Check 'CheckA' -Account 'pedro' -Risk Low
        $b = New-TestFinding -Check 'CheckB' -Account 'pedro' -Risk Low

        $result = @(Update-FindingRisk -Findings @($a, $b) -EscalationPerExtraFinding 2)

        $result | ForEach-Object { $_.Risk | Should -Be 'High' }
    }

    It 'does not raise when the same check finds an account twice' {
        $a = New-TestFinding -Check 'CheckA' -Account 'pedro' -Risk Low
        $b = New-TestFinding -Check 'CheckA' -Account 'pedro' -Risk Low

        $result = @(Update-FindingRisk -Findings @($a, $b) -EscalationPerExtraFinding 1)

        $result.Count | Should -Be 2
        $result | ForEach-Object { $_.Risk | Should -Be 'Low' }
    }

    It 'does not let one account influence another' {
        $a = New-TestFinding -Check 'CheckA' -Account 'pedro' -Risk Low
        $b = New-TestFinding -Check 'CheckB' -Account 'pedro' -Risk Low
        $other = New-TestFinding -Check 'CheckA' -Account 'anissa' -Risk Low

        $result = @(Update-FindingRisk -Findings @($a, $b, $other) -EscalationPerExtraFinding 1)

        ($result | Where-Object Account -eq 'pedro').Risk | Should -Not -Contain 'Low'
        ($result | Where-Object Account -eq 'anissa').Risk | Should -Be 'Low'
    }

    It 'leaves the original findings as they were' {
        $a = New-TestFinding -Check 'CheckA' -Account 'pedro' -Risk Low
        $b = New-TestFinding -Check 'CheckB' -Account 'pedro' -Risk Low

        $null = Update-FindingRisk -Findings @($a, $b) -EscalationPerExtraFinding 1

        $a.Risk | Should -Be 'Low'
        $a.Explanation | Should -Be 'Explanation CheckA.'
    }

    It 'returns nothing for an empty list' {
        @(Update-FindingRisk -Findings @() -EscalationPerExtraFinding 1).Count | Should -Be 0
    }

    It 'rejects EscalationPerExtraFinding <Value>' -ForEach @(
        @{ Value = 3 }
        @{ Value = -1 }
    ) {
        $a = New-TestFinding -Check 'CheckA' -Account 'pedro' -Risk Low

        { Update-FindingRisk -Findings @($a) -EscalationPerExtraFinding $Value } | Should -Throw
    }
}
