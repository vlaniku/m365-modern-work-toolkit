"""Each check has two parts:
fetch(client)  -> raw evidence (a dict), the only part that talks to Graph
evaluate(raw)  -> (status, detail), pure logic you can test without a tenant
"""
from datetime import datetime, timedelta, timezone
from pathlib import Path

GLOBAL_ADMIN_TEMPLATE_ID = "62e90394-69f5-4237-9190-012177145e10"
APPROVED_GUESTS_FILE = Path(__file__).resolve().parent.parent / "approved_guests.txt"


# C1: MFA enforced for all users (ISO 8.5, SOC 2 CC6.1)
def fetch_mfa(client):
    raw = {"security_defaults": client.get("/policies/identitySecurityDefaultsEnforcementPolicy")}
    try:
        raw["ca_policies"] = client.get("/identity/conditionalAccess/policies")
    except Exception as e:  # Conditional Access needs an Entra ID P1 license
        raw["ca_policies"] = None
        raw["ca_note"] = f"Conditional Access not readable: {e}"
    return raw


def evaluate_mfa(raw):
    if raw["security_defaults"].get("isEnabled"):
        return "pass", "Security defaults are enabled, so MFA is required for all users"
    for p in raw.get("ca_policies") or []:
        users = (p.get("conditions") or {}).get("users", {}).get("includeUsers", [])
        grants = (p.get("grantControls") or {}).get("builtInControls", [])
        if p.get("state") == "enabled" and "All" in users and "mfa" in grants:
            return "pass", f"Conditional Access policy '{p.get('displayName')}' requires MFA for all users"
    return "fail", "Security defaults are off and no enabled policy requires MFA for all users"


# C2: Global admin count (ISO 8.2, SOC 2 CC6.3)
def fetch_global_admins(client):
    roles = client.get("/directoryRoles")
    role = next((r for r in roles if r.get("roleTemplateId") == GLOBAL_ADMIN_TEMPLATE_ID), None)
    if role is None:
        return {"members": []}
    members = client.get(
        f"/directoryRoles/{role['id']}/members",
        params={"$select": "id,displayName,userPrincipalName"},
    )
    return {"members": members}


def evaluate_global_admins(raw, minimum=2, maximum=4):
    n = len(raw["members"])
    if n < minimum:
        return "fail", f"{n} Global Administrator(s); at least {minimum} needed so one account is not a single point of failure"
    if n > maximum:
        return "fail", f"{n} Global Administrators; more than {maximum} widens the privileged attack surface"
    return "pass", f"{n} Global Administrators, within the {minimum} to {maximum} range"


# C3: Guest accounts reviewed (ISO 5.18, SOC 2 CC6.2)
def load_approved_guests(path=APPROVED_GUESTS_FILE):
    if not Path(path).exists():
        return []
    lines = Path(path).read_text(encoding="utf-8").splitlines()
    return sorted({ln.strip().lower() for ln in lines if ln.strip() and not ln.startswith("#")})


def fetch_guests(client):
    guests = client.get(
        "/users",
        params={
            "$filter": "userType eq 'Guest'",
            "$select": "id,displayName,mail,userPrincipalName,createdDateTime",
            "$count": "true",
        },
        headers={"ConsistencyLevel": "eventual"},
    )
    # The approved list goes into the evidence, so an auditor sees what it was checked against
    return {"guests": guests, "approved": load_approved_guests()}


def evaluate_guests(raw):
    approved = set(raw["approved"])
    unapproved = [
        g.get("mail") or g.get("userPrincipalName")
        for g in raw["guests"]
        if (g.get("mail") or g.get("userPrincipalName") or "").lower() not in approved
    ]
    if unapproved:
        return "fail", f"{len(unapproved)} guest(s) not on the approved list: {', '.join(unapproved)}"
    return "pass", f"All {len(raw['guests'])} guest account(s) are on the approved list"


# C4: Audit logging active (ISO 8.15, SOC 2 CC7.2)
def fetch_audit_events(client, days=7):
    since = (datetime.now(timezone.utc) - timedelta(days=days)).strftime("%Y-%m-%dT%H:%M:%SZ")
    events = client.get(
        "/auditLogs/directoryAudits",
        params={"$filter": f"activityDateTime ge {since}", "$top": "5"},
        all_pages=False,  # a sample is enough to prove logging works
    )
    return {"since": since, "sample": events}


def evaluate_audit_events(raw):
    n = len(raw["sample"])
    if n == 0:
        return "fail", f"No directory audit events since {raw['since']}"
    return "pass", f"Directory audit log is recording events (sample of {n} since {raw['since']})"


CHECKS = [
    {"id": "C1", "name": "MFA enforced for all users", "iso": "8.5", "soc2": "CC6.1",
     "fetch": fetch_mfa, "evaluate": evaluate_mfa},
    {"id": "C2", "name": "Global admin count", "iso": "8.2", "soc2": "CC6.3",
     "fetch": fetch_global_admins, "evaluate": evaluate_global_admins},
    {"id": "C3", "name": "Guest accounts reviewed", "iso": "5.18", "soc2": "CC6.2",
     "fetch": fetch_guests, "evaluate": evaluate_guests},
    {"id": "C4", "name": "Audit logging active", "iso": "8.15", "soc2": "CC7.2",
     "fetch": fetch_audit_events, "evaluate": evaluate_audit_events},
]