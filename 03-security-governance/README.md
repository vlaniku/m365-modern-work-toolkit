# Security and governance

Covers: **Security and governance** (access permissions, information security, Microsoft Purview) and part of **AI and Copilot**.

| Script | What it does |
| --- | --- |
| `Get-CopilotReadinessReport.ps1` | Read-only HTML report: Copilot licences, public groups and Teams, guests, members without MFA. `-DemoData` works without a tenant. |
| `New-MfaConditionalAccessPolicy.ps1` | Requires MFA for everyone in **report-only** mode, always excluding a break-glass group. |
| `New-SensitivityLabels.ps1` | Creates four Purview sensitivity labels (Public, Internal, Confidential, Patient Data) and publishes them. |
| `New-PatientDataDlpPolicy.ps1` | Purview DLP policy that detects Dutch citizen service numbers (BSN) in Exchange, SharePoint and OneDrive, in simulation mode: it records matches and blocks nothing. |

## The thinking behind it

- **Report-only first.** A Conditional Access mistake can lock out a whole organisation. Watch the sign-in logs before enforcing.
- **Never without a break-glass exclusion.** Two emergency admin accounts, excluded from Conditional Access, kept for when everything else fails.
- **Simulate before blocking.** A DLP policy that blocks email on day one stops care work. Simulation shows how often patient numbers really move, so the blocking rules can be agreed with the organisation.
- **Labels before encryption.** Marking content is low risk. Encryption and auto-labelling need decisions from the organisation about who may open what.
- **Permissions before Copilot.** Copilot shows people what they already have access to, so oversharing is the first thing to fix.

Licensing: Conditional Access and the MFA registration report need Microsoft Entra ID P1. Sensitivity labels need a plan that includes Purview Information Protection (for example Microsoft 365 Business Premium or E3).

The labels and DLP scripts use the Exchange Online module (Connect-IPPSSession). Run them in a fresh `pwsh` window, not one where Microsoft Graph is already loaded.
