# Power Automate and Microsoft Graph

Covers: **Development** (workflows, integrations and agents with Power Automate, Copilot Studio and Microsoft Graph) and **Automation**.

| Item | What it is |
| --- | --- |
| [new-staff-request-flow.md](new-staff-request-flow.md) | Approval flow, built and tested: Forms request, approval, SharePoint list, Teams message, rejection email with the reason. |
| [graph-python/licence_report.py](graph-python/licence_report.py) | Python and Microsoft Graph: finds unassigned licences and disabled accounts that still hold a licence. |

The Copilot Studio agent is in [04-copilot](../04-copilot).

## Run the Python report

```bash
pip install -r graph-python/requirements.txt
python graph-python/licence_report.py --demo
```

For a real tenant, create an app registration with the application permissions `User.Read.All` and `Organization.Read.All`, grant admin consent, and set `M365_TENANT_ID`, `M365_CLIENT_ID` and `M365_CLIENT_SECRET` as environment variables. Never commit the secret.
