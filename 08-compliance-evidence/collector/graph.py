import os

import msal
import requests

GRAPH = "https://graph.microsoft.com/v1.0"


class GraphClient:
    """Small Microsoft Graph client: app-only token plus GET with paging."""

    def __init__(self, tenant_id, client_id, client_secret):
        self.app = msal.ConfidentialClientApplication(
            client_id,
            authority=f"https://login.microsoftonline.com/{tenant_id}",
            client_credential=client_secret,
        )

    @classmethod
    def from_env(cls):
        return cls(os.environ["TENANT_ID"], os.environ["CLIENT_ID"], os.environ["CLIENT_SECRET"])

    def _token(self):
        result = self.app.acquire_token_for_client(scopes=["https://graph.microsoft.com/.default"])
        if "access_token" not in result:
            raise RuntimeError(f"Token request failed: {result.get('error_description')}")
        return result["access_token"]

    def get(self, path, params=None, headers=None, all_pages=True):
        """Return a single object, or a list with every item of a collection."""
        url = GRAPH + path
        h = {"Authorization": f"Bearer {self._token()}"}
        if headers:
            h.update(headers)
        items = []
        while url:
            resp = requests.get(url, headers=h, params=params, timeout=30)
            resp.raise_for_status()
            data = resp.json()
            if "value" not in data:
                return data  # a single object, not a collection
            items.extend(data["value"])
            url = data.get("@odata.nextLink") if all_pages else None
            params = None  # the nextLink already carries the query
        return items