# Migration

Covers: **Implementation and projects** (migrations, implementations and technical changes in customer environments).

| Item | What it is |
| --- | --- |
| `Test-SharePointMigrationReadiness.ps1` | Read-only scan of a file share against the SharePoint and OneDrive limits: blocked characters and names, paths over 400 characters, files over 250 GB. Needs no tenant. |
| [migration-runbook.md](migration-runbook.md) | Before, during and after steps for moving a file share to SharePoint, with rollback. |

```powershell
./Test-SharePointMigrationReadiness.ps1 -Path 'D:\Shares\Planning' -TargetPath 'sites/planning/Shared Documents'
```
