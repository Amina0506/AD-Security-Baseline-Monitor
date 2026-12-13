function Export-BaselineReport {
    <#
    .SYNOPSIS
    Writes the findings to an HTML report.
    .DESCRIPTION
    Creates one self-contained HTML file (no internet needed) with a summary, colored
    buttons to filter on risk level, a search box, sortable columns and the explanation
    of every finding. All text that comes from AD is HTML-encoded before it is put in
    the page.
    .PARAMETER Findings
    The findings, as returned by the checks.
    .PARAMETER Path
    Where to write the report. Defaults to output\baseline-report-<date and time>.html in the repo.
    .EXAMPLE
    Export-BaselineReport -Findings $findings
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [object[]]$Findings,

        [ValidateNotNullOrEmpty()]
        [string]$Path = (Join-Path (Split-Path $PSScriptRoot -Parent) ('output\baseline-report-{0}.html' -f (Get-Date -Format 'yyyyMMdd-HHmmss')))
    )

    # Text from AD is never put in the page as it is: special characters are converted first
    $encode = { param($text) [System.Net.WebUtility]::HtmlEncode([string]$text) }

    # Most serious first
    $rank = @{ High = 0; Medium = 1; Low = 2 }
    $sorted = @($Findings | Sort-Object { $rank[$_.Risk] }, Account)

    $total = $sorted.Count
    $high = @($sorted | Where-Object { $_.Risk -eq 'High' }).Count
    $medium = @($sorted | Where-Object { $_.Risk -eq 'Medium' }).Count
    $low = @($sorted | Where-Object { $_.Risk -eq 'Low' }).Count

    # One row per finding
    $rows = foreach ($finding in $sorted) {
        $risk = & $encode $finding.Risk
        $account = & $encode $finding.Account
        $check = & $encode $finding.CheckName
        $setting = & $encode $finding.Setting
        $explanation = & $encode $finding.Explanation
        $evidence = & $encode $finding.Evidence
        $search = (& $encode "$($finding.Account) $($finding.CheckName) $($finding.Setting) $($finding.Explanation) $($finding.Evidence)").ToLower()

@"
<tbody class="finding" data-risk="$risk" data-rank="$($rank[$finding.Risk])" data-account="$($account.ToLower())" data-check="$($check.ToLower())" data-setting="$($setting.ToLower())" data-explanation="$($explanation.ToLower())" data-evidence="$($evidence.ToLower())" data-search="$search">
<tr>
<td><span class="badge $risk">$risk</span></td>
<td><strong>$account</strong></td>
<td>$check</td>
<td>$setting</td>
<td>$explanation</td>
<td class="evidence">$evidence</td>
</tr>
</tbody>
"@
    }

    if ($total -eq 0) {
        $table = '<p class="empty">No findings. The baseline is met.</p>'
    }
    else {
        $table = @"
<table id="findings">
<thead>
<tr>
<th data-key="rank">Risk</th>
<th data-key="account">Account</th>
<th data-key="check">Check</th>
<th data-key="setting">Setting</th>
<th data-key="explanation">Explanation</th>
<th data-key="evidence">Evidence</th>
</tr>
</thead>
$($rows -join "`n")
</table>
"@
    }

    $css = @'
:root {
    --text: #1d2433;
    --muted: #6b7385;
    --line: #e6e8ee;
    --page: #ffffff;
    --high: #b42318;      --high-bg: #fef0ee;
    --medium: #b54708;    --medium-bg: #fff4e5;
    --low: #8a6a00;       --low-bg: #fff8d6;
}
* { -webkit-print-color-adjust: exact; print-color-adjust: exact; box-sizing: border-box; }
body { font-family: "Segoe UI", Arial, sans-serif; margin: 0; color: var(--text); background: var(--page); }
main { max-width: 64rem; margin: 0 auto; padding: 2.5rem 1.5rem 4rem 1.5rem; }
h1 { margin: 0 0 2rem 0; font-size: 1.6rem; font-weight: 600; }
.meta { margin: 1.5rem 0 0 0; color: var(--muted); font-size: 0.85rem; }
.controls { display: flex; flex-wrap: wrap; gap: 0.5rem; align-items: center; margin-bottom: 0.8rem; }
button.filter { font: inherit; font-size: 0.9rem; padding: 0.35rem 0.9rem; border: 1px solid var(--line); border-radius: 999px; background: #fff; color: var(--text); cursor: pointer; }
button.filter:hover { border-color: #b9bfcc; }
button.filter .n { margin-left: 0.35rem; color: var(--muted); }
button.filter.active { background: var(--text); border-color: var(--text); color: #fff; }
button.filter.active .n { color: #d4d8e1; }
.tools { display: flex; gap: 0.5rem; margin-left: auto; }
input#search { font: inherit; font-size: 0.9rem; padding: 0.4rem 0.8rem; border: 1px solid var(--line); border-radius: 8px; min-width: 15rem; }
button#print { font: inherit; font-size: 0.9rem; padding: 0.4rem 0.9rem; border: 1px solid var(--line); border-radius: 8px; background: #fff; cursor: pointer; }
button#print:hover { border-color: #b9bfcc; }
#count { margin: 0 0 0.6rem 0; color: var(--muted); font-size: 0.85rem; }
table { width: 100%; border-collapse: collapse; }
thead th { text-align: left; padding: 0.6rem 0.5rem; color: var(--muted); font-size: 0.8rem; font-weight: 600; text-transform: uppercase; letter-spacing: 0.04em; border-bottom: 1px solid var(--text); }
th[data-key] { cursor: pointer; user-select: none; }
th.asc::after { content: " \25B2"; }
th.desc::after { content: " \25BC"; }
td { padding: 0.75rem 0.5rem 0 0.5rem; vertical-align: top; }
td { padding: 0.75rem 0.7rem; vertical-align: top; border-bottom: 1px solid var(--line); }
tr td:first-child { width: 6.5rem; }
td.evidence { color: var(--muted); font-size: 0.85rem; }
.badge { display: inline-block; padding: 0.1rem 0.65rem; border-radius: 999px; font-size: 0.8rem; font-weight: 600; }
.badge.High { background: var(--high-bg); color: var(--high); }
.badge.Medium { background: var(--medium-bg); color: var(--medium); }
.badge.Low { background: var(--low-bg); color: var(--low); }
.empty { padding: 1.2rem 0; color: var(--muted); }
[hidden] { display: none !important; }
@media print {
    .controls, #count { display: none; }
    main { padding: 0; max-width: none; }
    tbody.finding { page-break-inside: avoid; }
}
'@

    $js = @'
(function () {
    document.getElementById("print").addEventListener("click", function () { window.print(); });

    var table = document.getElementById("findings");
    if (!table) { return; }

    var rows = Array.prototype.slice.call(document.querySelectorAll("tbody.finding"));
    var search = document.getElementById("search");
    var count = document.getElementById("count");
    var filter = "All";

    // Show only the findings that match the risk button and the search text
    function apply() {
        var query = search.value.toLowerCase();
        var shown = 0;
        rows.forEach(function (row) {
            var okRisk = filter === "All" || row.dataset.risk === filter;
            var okText = row.dataset.search.indexOf(query) !== -1;
            row.hidden = !(okRisk && okText);
            if (!row.hidden) { shown++; }
        });
        count.textContent = "Showing " + shown + " of " + rows.length;
    }

    // Filter buttons
    Array.prototype.forEach.call(document.querySelectorAll("button.filter"), function (button) {
        button.addEventListener("click", function () {
            filter = button.dataset.filter;
            Array.prototype.forEach.call(document.querySelectorAll("button.filter"), function (b) { b.classList.remove("active"); });
            button.classList.add("active");
            apply();
        });
    });

    // Search box
    search.addEventListener("input", apply);

    // Sort on a column header; clicking again reverses the order
    var direction = {};
    Array.prototype.forEach.call(document.querySelectorAll("th[data-key]"), function (th) {
        th.addEventListener("click", function () {
            var key = th.dataset.key;
            direction[key] = direction[key] === "asc" ? "desc" : "asc";
            var factor = direction[key] === "asc" ? 1 : -1;

            rows.sort(function (a, b) {
                var x = a.dataset[key];
                var y = b.dataset[key];
                if (key === "rank") { return (Number(x) - Number(y)) * factor; }
                return x.localeCompare(y) * factor;
            });
            rows.forEach(function (row) { table.appendChild(row); });

            Array.prototype.forEach.call(document.querySelectorAll("th"), function (h) { h.classList.remove("asc", "desc"); });
            th.classList.add(direction[key]);
        });
    });

    apply();
})();
'@

    $generated = Get-Date -Format 'yyyy-MM-dd HH:mm'

    $html = @"
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>AD Baseline Report</title>
<style>
$css
</style>
</head>
<body>
<main>
<h1>AD Security Baseline Report</h1>
<div class="controls">
<button type="button" class="filter active" data-filter="All">All<span class="n">$total</span></button>
<button type="button" class="filter" data-filter="High">High<span class="n">$high</span></button>
<button type="button" class="filter" data-filter="Medium">Medium<span class="n">$medium</span></button>
<button type="button" class="filter" data-filter="Low">Low<span class="n">$low</span></button>
<div class="tools">
<input id="search" type="search" placeholder="Search">
<button type="button" id="print">Print</button>
</div>
</div>
<p id="count"></p>
$table
<p class="meta">Generated $generated</p>
</main>
<script>
$js
</script>
</body>
</html>
"@

    # Create the output folder if it is missing and write the report to diska
    try {
        $folder = Split-Path $Path -Parent
        if ($folder -and -not (Test-Path -Path $folder)) {
            New-Item -ItemType Directory -Path $folder -ErrorAction Stop | Out-Null
        }
        Set-Content -Path $Path -Value $html -Encoding utf8 -ErrorAction Stop
        Write-BaselineLog -Level Info -TestName 'Report' -Message "Report written to $Path with a total of   $total findings"
    }
    catch {
        Write-BaselineLog -Level Error -TestName 'Report' -Message "Could not write the report: $($_.Exception.Message)"
        throw "Could not write the report: $($_.Exception.Message)"
    }

    $Path
}
