# Change record

Covers: **Documentation** (document configurations, technical solutions and management procedures).

Fill this in for every configuration change in a customer environment.

| Field | Entry |
| --- | --- |
| Customer | |
| Change | One sentence: what changes |
| Reason | Ticket or request number, and why |
| Requested by | |
| Carried out by | |
| Date and time | |
| Systems affected | Exchange Online, Teams, SharePoint, Entra ID, Purview, ... |
| Risk | Low, medium or high, and what could go wrong |
| Tested where | Test tenant, pilot group, or not tested (explain) |
| Steps | Numbered, specific enough that a colleague could repeat them |
| Rollback | How to undo it, and how long that takes |
| Result | Done, partly done, rolled back |
| Follow-up | What the customer or the team still needs to do |

## Example

| Field | Entry |
| --- | --- |
| Customer | Demo care organisation |
| Change | Require MFA for all users through Conditional Access, report-only for two weeks |
| Reason | Security baseline before the Copilot pilot |
| Systems affected | Entra ID |
| Risk | Medium: users without MFA would be blocked once enforced |
| Tested where | Test tenant, then report-only in production |
| Steps | 1. Create break-glass group. 2. Run `New-MfaConditionalAccessPolicy.ps1`. 3. Review report-only results after 14 days. |
| Rollback | Set the policy to Off in the Entra admin center, effective within minutes |
| Result | Done (report-only) |
| Follow-up | Contact the users without MFA before enforcing |
