"""Write report.md: the latest run, as an auditor would want to read it."""
import argparse
import sqlite3

LATEST = """
SELECT r.run_id, r.started_at, res.check_id, res.check_name, res.iso_control,
       res.soc2_criteria, res.status, res.detail, res.evidence_sha256
FROM results AS res
JOIN runs AS r ON r.run_id = res.run_id
WHERE r.run_id = (SELECT MAX(run_id) FROM runs)
ORDER BY res.check_id
"""


def build_report(conn):
    rows = conn.execute(LATEST).fetchall()
    if not rows:
        return "# Compliance evidence report\n\nNo runs yet.\n"
    run_id, started_at = rows[0][0], rows[0][1]
    passed = sum(1 for r in rows if r[6] == "pass")
    lines = [
        "# Compliance evidence report",
        "",
        f"Run {run_id}, collected {started_at} (UTC). {passed} of {len(rows)} controls pass.",
        "",
        "| Check | ISO 27001 | SOC 2 | Status | Finding | Evidence hash |",
        "| --- | --- | --- | --- | --- | --- |",
    ]
    for _, _, cid, name, iso, soc2, status, detail, digest in rows:
        lines.append(f"| {cid} {name} | {iso} | {soc2} | {status.upper()} | {detail} | `{digest[:12]}` |")
    return "\n".join(lines) + "\n"


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--db", default="evidence.db")
    args = parser.parse_args()
    with open("report.md", "w", encoding="utf-8") as f:
        f.write(build_report(sqlite3.connect(args.db)))
    print("Wrote report.md")