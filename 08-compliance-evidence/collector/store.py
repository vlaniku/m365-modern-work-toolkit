import hashlib
import json
import sqlite3
from datetime import datetime, timezone

SCHEMA = """
CREATE TABLE IF NOT EXISTS runs (
    run_id      INTEGER PRIMARY KEY AUTOINCREMENT,
    started_at  TEXT NOT NULL,
    tenant_id   TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS results (
    result_id        INTEGER PRIMARY KEY AUTOINCREMENT,
    run_id           INTEGER NOT NULL REFERENCES runs(run_id),
    check_id         TEXT NOT NULL,
    check_name       TEXT NOT NULL,
    iso_control      TEXT NOT NULL,
    soc2_criteria    TEXT NOT NULL,
    status           TEXT NOT NULL CHECK (status IN ('pass', 'fail', 'error')),
    detail           TEXT NOT NULL,
    evidence_json    TEXT NOT NULL,
    evidence_sha256  TEXT NOT NULL,
    collected_at     TEXT NOT NULL
);
"""


def now_utc():
    return datetime.now(timezone.utc).isoformat(timespec="seconds")


def connect(db_path):
    conn = sqlite3.connect(db_path)
    conn.executescript(SCHEMA)
    return conn


def evidence_to_json(raw):
    # sort_keys makes the same evidence always produce the same text, so the hash is stable
    return json.dumps(raw, sort_keys=True, ensure_ascii=False, default=str)


def sha256(text):
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


def start_run(conn, tenant_id):
    cur = conn.execute("INSERT INTO runs (started_at, tenant_id) VALUES (?, ?)", (now_utc(), tenant_id))
    return cur.lastrowid


def save_result(conn, run_id, check, status, detail, raw, collected_at):
    evidence = evidence_to_json(raw)
    conn.execute(
        """INSERT INTO results (run_id, check_id, check_name, iso_control, soc2_criteria,
                                status, detail, evidence_json, evidence_sha256, collected_at)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)""",
        (run_id, check["id"], check["name"], check["iso"], check["soc2"],
         status, detail, evidence, sha256(evidence), collected_at),
    )