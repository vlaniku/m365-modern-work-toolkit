# Compliance evidence collector

Collects evidence for four Microsoft 365 security controls, maps each to ISO 27001:2022 and SOC 2, and stores every run with a timestamp and a SHA-256 hash so the evidence can be audited later.

Built as a learning project on a Microsoft 365 trial tenant.

## Controls

| ID | Check | ISO 27001:2022 | SOC 2 | Pass rule |
| --- | --- | --- | --- | --- |
| C1 | MFA enforced for all users | 8.5 Secure authentication | CC6.1 | Security defaults on, or an enabled Conditional Access policy requiring MFA for all users |
| C2 | Global admin count | 8.2 Privileged access rights | CC6.3 | Between 2 and 4 Global Administrators |
| C3 | Guest accounts reviewed | 5.18 Access rights | CC6.2 | Every guest is on the approved list |
| C4 | Audit logging active | 8.15 Logging | CC7.2 | At least one directory audit event in the last 7 days |

The control mapping is my own judgment and could reasonably differ for some checks.

## Permissions

The app uses four Microsoft Graph application permissions, all read-only. It cannot change anything in the tenant.

| Permission | Used by |
| --- | --- |
| Policy.Read.All | C1 |
| RoleManagement.Read.Directory | C2 |
| User.Read.All | C3 |
| AuditLog.Read.All | C4 |

## Run history from the trial tenant

| Run | Pass rate | What happened |
| --- | --- | --- |
| 1 | 25% | C2 to C4 returned errors: three permissions were set as delegated instead of application. Fixed in Entra |
| 2 | 75% | C2 failed: only one Global Administrator |
| 3 | 50% | C3 failed: an invited guest was not on the approved list |
| 4 | 75% | C3 passed after the guest was approved |
| 5 | 100% | C2 passed after a second emergency admin account was created |

See [docs/sample-report.md](docs/sample-report.md) for the latest report.

## How to run

    python -m venv .venv
    .venv\Scripts\Activate.ps1
    pip install -r requirements.txt
    copy .env.example .env      (then fill in your tenant ID, client ID and secret)
    python run.py               (collect evidence)
    python report.py            (write report.md from the latest run)
    python -m pytest -q         (15 offline tests)

SQL metrics are in `queries/metrics.sql`: latest status, pass rate per run, failures per control, and status changes between the last two runs.

## Design decisions

- Each check is split into `fetch` (talks to Graph) and `evaluate` (pure logic), so the logic is tested without a tenant.
- Results are `pass`, `fail` or `error`. A fail means the control is not met; an error means evidence could not be collected. They are kept apart because they mean different things to an auditor.
- Every piece of evidence is stored as JSON with a SHA-256 hash, so later changes can be detected.
- A failing check never stops the run. It is recorded as an error and the other checks continue.
- The client secret lives only in `.env`, which is excluded from Git, as is the evidence database.

## Limitations

- Four controls only.
- Runs against a trial tenant. Conditional Access checks need an Entra ID P1 license.
- The guest review uses a local text file as the approved list.