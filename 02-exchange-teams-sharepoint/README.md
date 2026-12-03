# Exchange Online, Teams, SharePoint and OneDrive

Covers: **Microsoft 365 management** (administration tasks and configuration changes across Exchange Online, Teams, SharePoint Online and OneDrive).

| Script | What it does |
| --- | --- |
| `New-SharedMailbox.ps1` | Creates a shared team mailbox and gives each member Full Access and Send As. Safe to run twice. |
| `New-StandardTeam.ps1` | Creates a private Team with at least two owners, a fixed set of channels, and guests unable to change channels. |
| `Get-SharingSettingsReport.ps1` | Read-only: the tenant's SharePoint and OneDrive sharing level, guest resharing and domain restrictions, each with its risk in plain words. |

SharePoint and OneDrive are also covered through the Team (each Team gets its own SharePoint site) and in [06-migration](../06-migration), which prepares file shares for SharePoint.

In a brand-new trial tenant the sharing report showed that Anyone links are allowed by default: one of the first settings to tighten for a care organisation.

## Modules

```powershell
Install-Module ExchangeOnlineManagement -Scope CurrentUser
Install-Module MicrosoftTeams -Scope CurrentUser
```

Run each script with `-DryRun` first.
