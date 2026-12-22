# AD Security Baseline Monitor

AD Security Baseline Monitor is a PowerShell tool that checks an Active Directory environment against a self-defined security baseline. The current AD state is compared with a "desired safe state" kept in a config file, and every deviation is reported with a risk level (Low, Medium or High) and an explanation.

## Table of contents

- [The problem](#the-problem)
- [How it works](#how-it-works)
- [Requirements](#requirements)
- [Usage](#usage)
- [Project structure](#project-structure)
- [Testing](#testing)
- [Limitations](#limitations)

## The problem

A misconfigured AD is one of the most common ways for an attacker to move sideways after a first break-in: an account with too many rights, a password that never expires, a forgotten member of an admin group. Tools such as BloodHound or PingCastle give a snapshot, but someone has to run them on purpose and judge the results against what "normal" should be. That often happens rarely or never, so small, well-meant changes pile up into a real risk.

This tool automates that comparison against an explicit baseline, so deviations show up quickly and consistently.

## How it works

```mermaid
flowchart LR
    CFG["config/baseline.psd1<br/>desired safe state"] --> CHK
    AD[("Active Directory<br/>read-only")] --> SCAN["Scan"]
    SCAN --> CHK["Checks"]
    CHK --> RISK["Risk levels"]
    RISK --> OUT["Report, log, drift"]
    RISK -. "only with -Repair" .-> REP["Repair"]
```

Scanning and checking are separate: the scan reads AD once, and the checks compare the result with the baseline.

## Requirements

- A Windows machine that can reach a domain controller, with PowerShell and the **ActiveDirectory module** (part of RSAT, already present on a domain controller).
- [Pester](https://pester.dev) 5, only to run the tests.

## Usage

Adapt `config\baseline.psd1` to your own domain (OU paths, exceptions) and run from the repo root:

```powershell
.\Invoke-BaselineScan.ps1
```

| Parameter | Description |
|---|---|
| `-ConfigPath` | Path to the baseline `.psd1`. Default: `config\baseline.psd1`. |
| `-Repair` | After the scan, repair the simple findings. Asks for confirmation for every change. |
| `-WhatIf` | With `-Repair`: show what would be repaired, but change nothing. |

Repair mode changes real AD objects. Run it with `-WhatIf` first and take a snapshot before the first real run.

## Project structure

```
AD-Security-Baseline-Monitor/
├── Invoke-BaselineScan.ps1           Main script: scan, checks, report, drift and optional repair
│
├── config/
│   └── baseline.psd1                 The baseline, as PowerShell data. Holds the critical groups and
│                                     their allowed members, the account types (by OU), exceptions,
│                                     inactivity limits, password policies, unsafe settings and the
│                                     risk levels (a base level per check)
│
├── functions/
│   ├── Import-BaselineConfig.ps1     Reads the baseline and checks that all sections are present
│   │
│   ├── Test-BaselineAdConnection.ps1 Stops the scan early when AD cannot be reached
│   │
│   ├── New-BaselineFinding.ps1       Creates a finding: one deviation with six fields
│   │                                 (CheckName, Account, Setting, Risk, Explanation, Evidence)
│   │
│   ├── Update-FindingRisk.ps1        Raises the risk of an account that appears in more than one
│   │                                 check
│   │
│   ├── Export-BaselineReport.ps1     Writes the HTML report
│   │
│   ├── Write-BaselineLog.ps1         Writes the JSON log
│   │
│   ├── Repair-BaselineFinding.ps1    Repair mode: fixes simple findings, supports -WhatIf,
│   │                                 asks confirmation per change and logs every change
│   │
│   ├── scan/                         Read-only functions that read AD: users, group members,
│   │                                 computers, OUs, Guest account, disabled users, delegation
│   │                                 and fine-grained password policies
│   │
│   ├── checks/                       One function per check, each returns findings. Checks look at
│   │                                 the context of an account (regular, privileged or service), not
│   │                                 at one setting alone.
│   │
│   └── drift/                        Saves every scan and compares it with the previous one
│
├── tests/                            Pester unit tests, laid out like functions/ (general, scan,
│                                     checks, drift). The AD cmdlets are mocked, so no AD is needed
│
└── output/                           Created at run time
    │
    ├── baseline-log.jsonl            The log: one JSON line per event (time, level, test name,
    │                                 message, user), including failed tests and failed repairs
    │
    ├── baseline-report-<date>.html   The HTML report: every finding with an explanation of why it
    │                                 is a risk. Filter, search, sort and print. It shows the state
    │                                 before any repair
    └── history/
        └── findings-<date>.json      The findings of one scan. The next scan compares itself with the
                                      newest one and reports how many findings are new, resolved or
                                      unchanged
```

## Testing

```powershell
Install-Module -Name Pester -Force -SkipPublisherCheck   # once, to download Pester
Invoke-Pester .\tests -Output Detailed
```

On top of the unit tests, the tool is run in a test environment with deliberately wrong situations, to check that exactly those deviations are found.

## Limitations

- The tool is only as good as its baseline: a wrong or incomplete config gives wrong or incomplete findings.
- The checks cover only part of what can go wrong in AD. Tools such as PingCastle and BloodHound are more extensive.
- Nested groups are unpacked one level. Risk levels and thresholds are own choices.
