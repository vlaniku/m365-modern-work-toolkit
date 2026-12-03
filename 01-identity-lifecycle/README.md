# Identity lifecycle: joiners and leavers

Covers: **Microsoft 365 management** and **Entra ID** from the job description.

| Script | What it does |
| --- | --- |
| `New-StaffOnboarding.ps1` | Creates users from a CSV, adds them to a licence group and their Teams, writes a report. Passwords never go to disk. |
| `Start-StaffOffboarding.ps1` | Blocks sign-in, revokes sessions, converts the mailbox to shared, sets an automatic reply, removes group memberships and direct licences, and logs every step. |
| `Set-OffboardedMailbox.ps1` | The Exchange part of offboarding. Called by the script above in a separate PowerShell process, so the Exchange and Graph modules do not clash. |

Both have `-DryRun`. Always run that first.

## Why offboarding runs in this order

The mailbox is converted to a shared mailbox **before** any licence is removed. A shared mailbox keeps the mail without needing a licence, so nothing is lost. Removing the licence first would put the mailbox on a countdown to deletion. If the mailbox steps fail, the script stops before touching groups or licences.

## Examples

```powershell
./New-StaffOnboarding.ps1 -CsvPath ./sample/new-staff.csv -Domain yourtenant.onmicrosoft.com -DryRun
./Start-StaffOffboarding.ps1 -UserPrincipalName anna.devries@yourtenant.onmicrosoft.com -ManagerUpn sanne.bakker@yourtenant.onmicrosoft.com -DryRun
```

## Permissions

- Graph: `User.ReadWrite.All`, `Group.ReadWrite.All`, `Directory.ReadWrite.All` (offboarding)
- Exchange Online: an Exchange administrator role for the mailbox steps
