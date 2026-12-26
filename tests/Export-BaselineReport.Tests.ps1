BeforeAll {
    # Load the real functions
    $root = Split-Path $PSScriptRoot -Parent
    . (Join-Path $root 'functions\New-BaselineFinding.ps1')
    . (Join-Path $root 'functions\Write-BaselineLog.ps1')
    . (Join-Path $root 'functions\Export-BaselineReport.ps1')

    # Fake findings: 1 High, 1 Medium, 2 Low, on purpose not in order
    $findings = @(
        New-BaselineFinding -CheckName 'c1' -Account 'acc-low-b' -Setting 's' -Risk Low -Explanation 'Why low b'
        New-BaselineFinding -CheckName 'c2' -Account 'acc-medium' -Setting 's' -Risk Medium -Explanation 'Why it matters'
        New-BaselineFinding -CheckName 'c3' -Account 'acc-low-a' -Setting 's' -Risk Low -Explanation 'Why low a'
        New-BaselineFinding -CheckName 'c4' -Account 'acc-high' -Setting 's' -Risk High -Explanation 'Why high'
    )
}

Describe 'Export-BaselineReport' {

    BeforeEach {
        # A new report file name for every test
        $path = Join-Path $TestDrive "report-$([guid]::NewGuid()).html"
        Mock Write-BaselineLog {}
    }

    It 'returns the path and the file exists' {
        $result = Export-BaselineReport -Findings $findings -Path $path

        $result | Should -Be $path
        Test-Path -Path $path | Should -BeTrue
    }

    It 'puts the accounts and the explanations in the report' {
        $null = Export-BaselineReport -Findings $findings -Path $path
        $html = Get-Content -Path $path -Raw

        $html | Should -BeLike '*acc-high*'
        $html | Should -BeLike '*acc-medium*'
        $html | Should -BeLike '*Why it matters*'
    }

    It 'shows the right numbers on the filter buttons' {
        $null = Export-BaselineReport -Findings $findings -Path $path
        $html = Get-Content -Path $path -Raw

        $html | Should -BeLike '*data-filter="All">All<span class="n">4</span>*'
        $html | Should -BeLike '*data-filter="High">High<span class="n">1</span>*'
        $html | Should -BeLike '*data-filter="Medium">Medium<span class="n">1</span>*'
        $html | Should -BeLike '*data-filter="Low">Low<span class="n">2</span>*'
    }

    It 'sorts the most serious first, and by account within the same level' {
        $null = Export-BaselineReport -Findings $findings -Path $path
        $html = Get-Content -Path $path -Raw

        $positions = 'acc-high', 'acc-medium', 'acc-low-a', 'acc-low-b' | ForEach-Object { $html.IndexOf($_) }

        ($positions -join ',') | Should -Be (($positions | Sort-Object) -join ',')
    }

    It 'encodes text from AD so it cannot run as code' {
        $evil = New-BaselineFinding -CheckName 'c' -Account '<script>alert(1)</script>' -Setting 's' -Risk Low -Explanation 'a "quoted" & text'

        $null = Export-BaselineReport -Findings @($evil) -Path $path
        $html = Get-Content -Path $path -Raw

        $html | Should -Not -BeLike '*<script>alert(1)</script>*'
        $html | Should -BeLike '*&lt;script&gt;alert(1)&lt;/script&gt;*'
        $html | Should -BeLike '*a &quot;quoted&quot; &amp; text*'
    }

    It 'shows a message and no table when there are no findings' {
        $null = Export-BaselineReport -Findings @() -Path $path
        $html = Get-Content -Path $path -Raw

        $html | Should -BeLike '*No findings. The baseline is met.*'
        $html | Should -Not -BeLike '*<table id="findings">*'
    }

    It 'creates the folder when it does not exist' {
        $newPath = Join-Path $TestDrive 'new\folder\report.html'

        $null = Export-BaselineReport -Findings $findings -Path $newPath

        Test-Path -Path $newPath | Should -BeTrue
    }

    It 'writes an info line to the log' {
        $null = Export-BaselineReport -Findings $findings -Path $path

        Should -Invoke Write-BaselineLog -Times 1 -Exactly -ParameterFilter {
            $Level -eq 'Info' -and $TestName -eq 'Report'
        }
    }

    It 'throws and logs an error when the report cannot be written' {
        # A file where the folder should be: writing underneath it fails
        $blocker = Join-Path $TestDrive 'blocker.txt'
        Set-Content -Path $blocker -Value 'x'
        $badPath = Join-Path $blocker 'report.html'

        { Export-BaselineReport -Findings $findings -Path $badPath } |
        Should -Throw -ExpectedMessage 'Could not write the report*'

        Should -Invoke Write-BaselineLog -Times 1 -Exactly -ParameterFilter {
            $Level -eq 'Error' -and $TestName -eq 'Report'
        }
    }

    It 'rejects an empty path' {
        { Export-BaselineReport -Findings $findings -Path '' } | Should -Throw
    }
}
