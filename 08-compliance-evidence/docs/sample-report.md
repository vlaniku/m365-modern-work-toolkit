# Compliance evidence report

Run 5, collected 2026-12-18T13:52:05+00:00 (UTC). 4 of 4 controls pass.

| Check | ISO 27001 | SOC 2 | Status | Finding | Evidence hash |
| --- | --- | --- | --- | --- | --- |
| C1 MFA enforced for all users | 8.5 | CC6.1 | PASS | Security defaults are enabled, so MFA is required for all users | `d51041d34c6a` |
| C2 Global admin count | 8.2 | CC6.3 | PASS | 2 Global Administrators, within the 2 to 4 range | `65ab9ff97c6b` |
| C3 Guest accounts reviewed | 5.18 | CC6.2 | PASS | All 1 guest account(s) are on the approved list | `a1464aa963b8` |
| C4 Audit logging active | 8.15 | CC7.2 | PASS | Directory audit log is recording events (sample of 5 since 2026-12-11T13:52:07Z) | `249ce980cab6` |
