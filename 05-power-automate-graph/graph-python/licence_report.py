"""Licence cost report for a Microsoft 365 tenant, using Microsoft Graph from Python.

Finds two common sources of wasted licence spend:
  1. Licences bought but not assigned.
  2. Disabled accounts (people who left) that still hold a licence.

Authentication uses an app registration with application permissions
(client credentials), the same pattern used for scheduled jobs:
  - User.Read.All
  - Organization.Read.All
Admin consent is required for both.

Settings come from environment variables, never from the code:
  M365_TENANT_ID, M365_CLIENT_ID, M365_CLIENT_SECRET

Usage:
  python licence_report.py --demo          # sample data, no tenant needed
  python licence_report.py --out report    # real tenant, writes report_*.csv
"""

from __future__ import annotations

import argparse
import csv
import os
import sys
from pathlib import Path

GRAPH = "https://graph.microsoft.com/v1.0"


def get_token() -> str:
    import msal

    tenant = os.environ["M365_TENANT_ID"]
    app = msal.ConfidentialClientApplication(
        client_id=os.environ["M365_CLIENT_ID"],
        client_credential=os.environ["M365_CLIENT_SECRET"],
        authority=f"https://login.microsoftonline.com/{tenant}",
    )
    result = app.acquire_token_for_client(scopes=["https://graph.microsoft.com/.default"])
    if "access_token" not in result:
        raise SystemExit(f"Could not get a token: {result.get('error_description', result)}")
    return result["access_token"]


def get_all(url: str, token: str) -> list[dict]:
    """Follow @odata.nextLink until every page is read."""
    import requests

    headers = {"Authorization": f"Bearer {token}"}
    items: list[dict] = []
    while url:
        response = requests.get(url, headers=headers, timeout=30)
        response.raise_for_status()
        data = response.json()
        items.extend(data.get("value", []))
        url = data.get("@odata.nextLink")
    return items


def load_tenant() -> tuple[list[dict], list[dict]]:
    token = get_token()
    skus = get_all(f"{GRAPH}/subscribedSkus", token)
    users = get_all(
        f"{GRAPH}/users?$select=displayName,userPrincipalName,accountEnabled,assignedLicenses&$top=999",
        token,
    )
    return skus, users


def load_demo() -> tuple[list[dict], list[dict]]:
    skus = [
        {"skuId": "a", "skuPartNumber": "SPB", "consumedUnits": 212, "prepaidUnits": {"enabled": 250}},
        {"skuId": "b", "skuPartNumber": "Microsoft_365_Copilot", "consumedUnits": 8, "prepaidUnits": {"enabled": 25}},
    ]
    users = [
        {"displayName": "Anna de Vries", "userPrincipalName": "anna.devries@demo.example",
         "accountEnabled": True, "assignedLicenses": [{"skuId": "a"}]},
        {"displayName": "Former Employee", "userPrincipalName": "former.employee@demo.example",
         "accountEnabled": False, "assignedLicenses": [{"skuId": "a"}, {"skuId": "b"}]},
        {"displayName": "Old Planner", "userPrincipalName": "old.planner@demo.example",
         "accountEnabled": False, "assignedLicenses": []},
    ]
    return skus, users


def build_report(skus: list[dict], users: list[dict]) -> tuple[list[dict], list[dict]]:
    sku_names = {s["skuId"]: s["skuPartNumber"] for s in skus}

    licence_rows = []
    for s in sorted(skus, key=lambda s: s["skuPartNumber"]):
        bought = s.get("prepaidUnits", {}).get("enabled", 0)
        used = s.get("consumedUnits", 0)
        licence_rows.append({"plan": s["skuPartNumber"], "bought": bought, "assigned": used, "unassigned": bought - used})

    disabled_rows = []
    for u in users:
        if u.get("accountEnabled") is False and u.get("assignedLicenses"):
            plans = [sku_names.get(l["skuId"], l["skuId"]) for l in u["assignedLicenses"]]
            disabled_rows.append({
                "name": u.get("displayName", ""),
                "userPrincipalName": u.get("userPrincipalName", ""),
                "licences": "; ".join(plans),
            })
    return licence_rows, disabled_rows


def write_csv(path: Path, rows: list[dict]) -> None:
    if not rows:
        path.write_text("none found\n", encoding="utf-8")
        return
    with path.open("w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=list(rows[0].keys()))
        writer.writeheader()
        writer.writerows(rows)


def main() -> int:
    parser = argparse.ArgumentParser(description="Microsoft 365 licence cost report")
    parser.add_argument("--demo", action="store_true", help="use sample data instead of a tenant")
    parser.add_argument("--out", default="report", help="file name prefix for the CSV files")
    args = parser.parse_args()

    skus, users = load_demo() if args.demo else load_tenant()
    licence_rows, disabled_rows = build_report(skus, users)

    write_csv(Path(f"{args.out}_licences.csv"), licence_rows)
    write_csv(Path(f"{args.out}_disabled_with_licences.csv"), disabled_rows)

    unassigned = sum(r["unassigned"] for r in licence_rows)
    print(f"Plans: {len(licence_rows)}, unassigned licences: {unassigned}")
    print(f"Disabled accounts still holding licences: {len(disabled_rows)}")
    for r in disabled_rows:
        print(f"  {r['userPrincipalName']}: {r['licences']}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
