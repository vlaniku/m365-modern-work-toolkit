# Microsoft 365 Modern Work toolkit

Scripts, runbooks and designs for running Microsoft 365 for a care organisation: onboarding and offboarding, Exchange and Teams administration, security baselines, Copilot readiness, migrations and first-line support.

Built with PowerShell, Microsoft Graph and Python. Every script that changes something has a `-DryRun` mode, and the read-only tools say so at the top.

## What is covered

| Area | Folder | Main items |
| --- | --- | --- |
| Microsoft 365 management | [01-identity-lifecycle](01-identity-lifecycle), [02-exchange-teams-sharepoint](02-exchange-teams-sharepoint) | Onboarding from CSV, offboarding in a safe order, shared mailboxes, standard Teams, sharing settings report |
| Technical support | [07-support](07-support) | Sign-in diagnostics script, troubleshooting runbook |
| Implementation and projects | [06-migration](06-migration) | File share scan against SharePoint limits, migration runbook |
| Automation | all folders | PowerShell with Microsoft Graph, Exchange Online and Teams modules |
| Security and governance | [03-security-governance](03-security-governance) | MFA Conditional Access in report-only, Purview sensitivity labels, DLP for Dutch patient numbers (BSN), readiness report |
| AI and Copilot | [04-copilot](04-copilot) | Copilot rollout checklist, IT helpdesk agent built and tested in Copilot Studio |
| Development | [05-power-automate-graph](05-power-automate-graph) | New staff approval flow built and tested in Power Automate, Python and Graph licence cost report |
| Documentation | [docs](docs), every README | Change record template, runbooks, a README per folder |
| Compliance and audit evidence | [08-compliance-evidence](08-compliance-evidence/) | Python tool that checks four security controls, maps them to ISO 27001 and SOC 2, and stores every run with a SHA-256 hash for audit |

## Principles

- **Dry run first.** See what will happen before anything changes.
- **Least risk first.** Report-only before enforced, labels before encryption, read-only reports before changes.
- **Permissions before Copilot.** Copilot shows people what they can already open, so access is fixed first.
- **No secrets in code.** Passwords are never written to disk; app secrets come from environment variables.
- **Written down.** Every change gets a record, and every repeated incident becomes a guide or a script.

## Quick start

Requires PowerShell 7. Scripts that use Microsoft Graph take `-TenantId`, so Windows cannot sign you in to the wrong tenant.

```powershell
Install-Module Microsoft.Graph, ExchangeOnlineManagement, MicrosoftTeams -Scope CurrentUser

# Works without any tenant
./03-security-governance/Get-CopilotReadinessReport.ps1 -DemoData
./06-migration/Test-SharePointMigrationReadiness.ps1 -Path 'C:\SomeFolder'
python ./05-power-automate-graph/graph-python/licence_report.py --demo

# Dry runs
./01-identity-lifecycle/New-StaffOnboarding.ps1 -CsvPath ./01-identity-lifecycle/sample/new-staff.csv -Domain yourtenant.onmicrosoft.com -TenantId yourtenant.onmicrosoft.com -DryRun
```

Use a test or trial tenant. Never run new scripts against a production tenant first.

The Exchange Online and Microsoft Graph modules clash when loaded in the same PowerShell session (they ship different versions of the same sign-in library). Run Exchange scripts in a fresh `pwsh` window. The offboarding script handles this itself by running its mailbox steps in a separate process.

## Test status

| Item | Tested in trial tenant |
| --- | --- |
| New-StaffOnboarding.ps1 | yes: users created, accents handled, safe to run twice |
| Start-StaffOffboarding.ps1 | yes: sign-in blocked, mailbox converted with auto reply, removed from Team and licence group |
| New-SharedMailbox.ps1 | yes |
| New-StandardTeam.ps1 | yes, after fixing an empty description and a Teams timeout |
| Get-CopilotReadinessReport.ps1 | yes: found 3 public groups; MFA check fixed to flag accounts missing from Microsoft's report |
| New-MfaConditionalAccessPolicy.ps1 | yes: created in report-only mode with a break-glass exclusion |
| New-SensitivityLabels.ps1 | yes: four labels created and published |
| New-PatientDataDlpPolicy.ps1 | yes: BSN policy created in simulation mode |
| Get-SharingSettingsReport.ps1 | yes: found Anyone links allowed by default in a new tenant |
| Test-SharePointMigrationReadiness.ps1 | yes, on a local folder (5,269 files) |
| Get-UserSignInDiagnostics.ps1 | yes: account and MFA checks; sign-in log still empty in the new tenant |
| licence_report.py | yes: app registration with application permissions; 21 unassigned licences, no disabled accounts holding one |
| Copilot Studio agent | yes: built with a trial licence, all six test questions passed in the test chat; not published |
| Power Automate flow | yes: approved request added to the SharePoint list and posted in Teams; rejected request emailed back with the reason |
