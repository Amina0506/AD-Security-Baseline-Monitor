# AD Security Baseline Monitor

AD Security Baseline Monitor is a PowerShell tool that checks an Active Directory environment against a self-defined security baseline. The current AD state is compared with a "desired safe state" kept in a config file, and every deviation is reported with a risk level (Low, Medium or High) and an explanation.

## Table of contents

- [The problem](#the-problem)
- [How it works](#how-it-works)
- [Requirements](#requirements)
- [Usage](#usage)
- [Access control](#access-control)
- [Project structure](#project-structure)
- [Testing](#testing)
- [Limitations](#limitations)
- [Sources](#sources)
- [Use of AI](#use-of-ai)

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
| `-Repair` | After the scan, repair the simple findings. Asks for confirmation for every change. Only allowed for a role that may repair (see [Access control](#access-control)). |
| `-WhatIf` | With `-Repair`: show what would be repaired, but change nothing. |

Repair mode changes real AD objects. Run it with `-WhatIf` first and take a snapshot before the first real run.

## Access control

The tool has two roles. The role of the person who runs the script is decided by membership of an AD security group. The groups and what each role may do are set in the `AccessControl` section of `config\baseline.psd1`.

| Role | AD security group | Checks it may run | Repair mode (`-Repair`) |
|---|---|---|---|
| Admin | `BaselineMonitor-Admins` | All checks | Allowed |
| Helpdesk | `BaselineMonitor-Helpdesk` | Inactive accounts, computer accounts, password never expires, OU protection, Guest account | Not allowed |

**Setup (once, as a domain admin).** The two groups must exist in AD, and users must be added to them:

```powershell
New-ADGroup -Name 'BaselineMonitor-Admins' -GroupScope Global -GroupCategory Security
New-ADGroup -Name 'BaselineMonitor-Helpdesk' -GroupScope Global -GroupCategory Security
Add-ADGroupMember -Identity 'BaselineMonitor-Admins' -Members 'SomeAdmin'
Add-ADGroupMember -Identity 'BaselineMonitor-Helpdesk' -Members 'SomeHelpdeskUser'
```

Being a Domain Admin is not enough: the role comes only from these two groups. If you want other group names, change them in the config.

**What happens when the script starts:**

- The tool reads the members of the role groups (including members of groups inside them) and works out the role of the current user.
- A user who is in **no** role group gets "Access denied". The attempt is written to the log and the scan stops.
- A user in **both** groups gets the rights of both roles added together.
- A role that may not repair gets an error when it uses `-Repair`, and the scan stops. This is also logged.
- A role that may run only some checks only runs those checks. The other checks are not executed, so their results (and the risk raised by them) never show up.
- The drift comparison and the history are only used for a scan with all checks, so a scan of the helpdesk role never ends up as the "previous scan" of an admin.
- If a role group cannot be read (for example because it does not exist), the tool logs an error and stops. It never gives rights when it cannot check them.

The rights are part of the config, so a new role or another list of checks is a change in `baseline.psd1` and not in the code.

## Project structure

```
AD-Security-Baseline-Monitor/
├── Invoke-BaselineScan.ps1           Main script: scan, checks, report, drift and optional repair
|
├── ADSecurityBaseline.psm1           The module: loads all functions in functions/ and exports them
|
├── ADSecurityBaseline.psd1           The module manifest: name, version, dependencies and exported functions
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
│   ├── Get-BaselineRole.ps1          Finds the role of the user from the AD group membership
│   │
│   ├── Test-BaselineCheckAllowed.ps1 Tells whether the role of the user may run a check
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
- The access control is part of the script itself. Anyone who can change the script or the config can get around it. It limits what the tool shows and does, but it does not replace permissions in AD.

## Sources

- Microsoft, Best Practices for Securing Active Directory. The selection of checks is based on the security guidance of Microsoft for Active Directory. https://learn.microsoft.com/windows-server/identity/ad-ds/plan/security-best-practices/best-practices-for-securing-active-directory
- PingCastle, an audit tool for Active Directory. Compared with this tool in the design, and the base risk levels are partly inspired by its scoring. https://www.pingcastle.com
- BloodHound, a tool that maps attack paths in Active Directory. Compared with this tool in the design. https://github.com/SpecterOps/BloodHound
- Microsoft Learn and the documentation of PowerShell. https://learn.microsoft.com/powershell/

The thresholds in the baseline (for example the days of inactivity) are my own choices and have no official source.

## Use of AI

For this project, an AI assistant (Claude) was used as a learning and troubleshooting tool during development. It was used for:

* Project structure and architecture (for example separating the scan from the checks, and the baseline in a PSD1 file)
* General debugging
* Writing the Pester unit tests (drafted with AI, then run and corrected by me)
* The access control (`Get-BaselineRole`, `Test-BaselineCheckAllowed` and the changes in the main script)
* Documentation: this README and the texts of my project planning (drafted with AI, reviewed by me)

All code was run and tested in a lab (a Windows Server domain controller in a VM) and with the Pester tests.
