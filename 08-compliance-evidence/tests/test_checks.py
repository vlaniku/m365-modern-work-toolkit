import json
import sqlite3

from collector import checks, store
from run import run_checks


# ---------- evaluate logic, no tenant needed ----------

def test_mfa_passes_with_security_defaults():
    raw = {"security_defaults": {"isEnabled": True}, "ca_policies": []}
    assert checks.evaluate_mfa(raw)[0] == "pass"


def test_mfa_passes_with_enabled_ca_policy():
    policy = {"displayName": "Require MFA", "state": "enabled",
              "conditions": {"users": {"includeUsers": ["All"]}},
              "grantControls": {"builtInControls": ["mfa"]}}
    raw = {"security_defaults": {"isEnabled": False}, "ca_policies": [policy]}
    assert checks.evaluate_mfa(raw)[0] == "pass"


def test_mfa_fails_when_policy_is_report_only():
    policy = {"displayName": "Require MFA", "state": "enabledForReportingButNotEnforced",
              "conditions": {"users": {"includeUsers": ["All"]}},
              "grantControls": {"builtInControls": ["mfa"]}}
    raw = {"security_defaults": {"isEnabled": False}, "ca_policies": [policy]}
    assert checks.evaluate_mfa(raw)[0] == "fail"


def test_mfa_fails_when_conditional_access_unreadable():
    raw = {"security_defaults": {"isEnabled": False}, "ca_policies": None}
    assert checks.evaluate_mfa(raw)[0] == "fail"


def test_global_admins_fail_with_one_admin():
    assert checks.evaluate_global_admins({"members": [{"id": "1"}]})[0] == "fail"


def test_global_admins_pass_with_two():
    assert checks.evaluate_global_admins({"members": [{"id": "1"}, {"id": "2"}]})[0] == "pass"


def test_global_admins_fail_with_five():
    members = [{"id": str(i)} for i in range(5)]
    assert checks.evaluate_global_admins({"members": members})[0] == "fail"


def test_guests_fail_when_one_is_not_approved():
    raw = {"guests": [{"mail": "a@x.com"}, {"mail": "B@y.com"}], "approved": ["a@x.com"]}
    status, detail = checks.evaluate_guests(raw)
    assert status == "fail" and "B@y.com" in detail


def test_guests_match_is_case_insensitive():
    raw = {"guests": [{"mail": "A@X.com"}], "approved": ["a@x.com"]}
    assert checks.evaluate_guests(raw)[0] == "pass"


def test_guests_pass_when_there_are_none():
    assert checks.evaluate_guests({"guests": [], "approved": []})[0] == "pass"


def test_audit_fails_when_no_events():
    assert checks.evaluate_audit_events({"since": "2026-12-11T00:00:00Z", "sample": []})[0] == "fail"


# ---------- data and mapping validation ----------

def test_every_check_is_mapped_and_ids_are_unique():
    ids = [c["id"] for c in checks.CHECKS]
    assert len(ids) == len(set(ids))
    for c in checks.CHECKS:
        assert c["iso"] and c["soc2"] and callable(c["fetch"]) and callable(c["evaluate"])


class FakeClient:
    """Returns canned Graph responses, so the whole run is tested offline."""
    RESPONSES = {
        "/policies/identitySecurityDefaultsEnforcementPolicy": {"isEnabled": True},
        "/identity/conditionalAccess/policies": [],
        "/directoryRoles": [{"id": "r1", "roleTemplateId": checks.GLOBAL_ADMIN_TEMPLATE_ID}],
        "/directoryRoles/r1/members": [{"id": "u1", "userPrincipalName": "admin@contoso.com"}],
        "/users": [],
        "/auditLogs/directoryAudits": [{"id": "e1", "activityDisplayName": "Add user"}],
    }

    def get(self, path, params=None, headers=None, all_pages=True):
        return self.RESPONSES[path]


def test_full_run_saves_valid_evidence(tmp_path):
    conn = store.connect(tmp_path / "test.db")
    run_id = run_checks(FakeClient(), conn, "test-tenant")
    rows = conn.execute(
        "SELECT check_id, status, evidence_json, evidence_sha256, collected_at FROM results WHERE run_id = ?",
        (run_id,),
    ).fetchall()
    assert len(rows) == len(checks.CHECKS)
    statuses = {r[0]: r[1] for r in rows}
    assert statuses == {"C1": "pass", "C2": "fail", "C3": "pass", "C4": "pass"}
    for _, status, evidence, digest, collected_at in rows:
        assert status in {"pass", "fail", "error"}
        assert store.sha256(evidence) == digest  # evidence was not changed after it was saved
        assert collected_at.endswith("+00:00")  # timestamps are in UTC
        json.loads(evidence)  # evidence is valid JSON


def test_a_broken_check_is_recorded_as_error_not_crash(tmp_path):
    def broken_fetch(client):
        raise PermissionError("403 Forbidden")
    broken = [{"id": "X1", "name": "Broken", "iso": "8.5", "soc2": "CC6.1",
               "fetch": broken_fetch, "evaluate": checks.evaluate_mfa}]
    conn = store.connect(tmp_path / "test.db")
    run_checks(FakeClient(), conn, "test-tenant", checks=broken)
    status = conn.execute("SELECT status FROM results").fetchone()[0]
    assert status == "error"


def test_database_rejects_an_invalid_status(tmp_path):
    conn = store.connect(tmp_path / "test.db")
    run_id = store.start_run(conn, "t")
    try:
        store.save_result(conn, run_id, checks.CHECKS[0], "maybe", "x", {}, store.now_utc())
        assert False, "invalid status was accepted"
    except sqlite3.IntegrityError:
        pass