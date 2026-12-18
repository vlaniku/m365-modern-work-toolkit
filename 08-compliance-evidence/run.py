import argparse
import os

from collector import store
from collector.checks import CHECKS


def run_checks(client, conn, tenant_id, checks=CHECKS):
    run_id = store.start_run(conn, tenant_id)
    for check in checks:
        collected_at = store.now_utc()
        try:
            raw = check["fetch"](client)
            status, detail = check["evaluate"](raw)
        except Exception as e:  # never let one broken check stop the run
            raw, status, detail = {"error": repr(e)}, "error", f"Could not collect evidence: {e}"
        store.save_result(conn, run_id, check, status, detail, raw, collected_at)
        print(f"[{status.upper():5}] {check['id']} {check['name']}: {detail}")
    conn.commit()
    return run_id


def main():
    from dotenv import load_dotenv
    from collector.graph import GraphClient

    parser = argparse.ArgumentParser(description="Collect M365 compliance evidence")
    parser.add_argument("--db", default="evidence.db")
    args = parser.parse_args()

    load_dotenv()
    client = GraphClient.from_env()
    conn = store.connect(args.db)
    run_id = run_checks(client, conn, os.environ["TENANT_ID"])
    print(f"Run {run_id} saved to {args.db}")


if __name__ == "__main__":
    main()