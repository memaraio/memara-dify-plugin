"""HTTP client for Memara `/api/v1/dify` (Dify plugin tools)."""

from __future__ import annotations

import os
from collections.abc import Mapping as MappingABC
from typing import Any, Mapping
import httpx

PLUGIN_VERSION = os.environ.get("MEMARA_DIFY_PLUGIN_VERSION", "0.1.5")


def user_agent() -> str:
    return f"memara-dify-plugin/{PLUGIN_VERSION}"


def default_headers(api_key: str) -> dict[str, str]:
    return {
        "Authorization": f"Bearer {api_key}",
        "User-Agent": user_agent(),
        "Accept": "application/json",
    }


def join_api_root(base_url: str) -> str:
    """Return base + ``/api/v1/dify`` (no trailing slash)."""
    root = base_url.strip().rstrip("/")
    if root.endswith("/api/v1/dify"):
        return root
    return f"{root}/api/v1/dify"


class MemaraDifyApiError(Exception):
    def __init__(self, message: str, *, status_code: int | None = None, body: Any = None):
        super().__init__(message)
        self.status_code = status_code
        self.body = body


def _raise_for_status(resp: httpx.Response) -> None:
    if resp.is_success:
        return
    try:
        body = resp.json()
    except Exception:
        body = resp.text
    raise MemaraDifyApiError(
        f"Memara API error {resp.status_code}",
        status_code=resp.status_code,
        body=body,
    )


class MemaraDifyClient:
    """Small synchronous client for Dify tool invocations (short-lived)."""

    def __init__(
        self,
        base_url: str,
        api_key: str,
        *,
        timeout: float = 60.0,
    ) -> None:
        self._api_root = join_api_root(base_url)
        self._api_key = api_key
        self._timeout = timeout

    def _url(self, path: str) -> str:
        p = path if path.startswith("/") else f"/{path}"
        return f"{self._api_root}{p}"

    def get(
        self,
        path: str,
        *,
        params: Any = None,
    ) -> Any:
        """GET request. ``params`` may be a dict or list of tuples (e.g. repeated ``tags``)."""
        with httpx.Client(timeout=self._timeout) as client:
            r = client.get(
                self._url(path),
                params=params,
                headers=default_headers(self._api_key),
            )
            _raise_for_status(r)
            return r.json() if r.content else {}

    def post(self, path: str, *, json_body: Any = None) -> Any:
        with httpx.Client(timeout=self._timeout) as client:
            r = client.post(
                self._url(path),
                json=json_body,
                headers={**default_headers(self._api_key), "Content-Type": "application/json"},
            )
            _raise_for_status(r)
            return r.json() if r.content else {}

    def put(self, path: str, *, json_body: Any = None) -> Any:
        with httpx.Client(timeout=self._timeout) as client:
            r = client.put(
                self._url(path),
                json=json_body,
                headers={**default_headers(self._api_key), "Content-Type": "application/json"},
            )
            _raise_for_status(r)
            return r.json() if r.content else {}

    def delete(self, path: str) -> Any:
        with httpx.Client(timeout=self._timeout) as client:
            r = client.delete(self._url(path), headers=default_headers(self._api_key))
            _raise_for_status(r)
            return r.json() if r.content else {}


def validate_credentials(base_url: str, api_key: str, *, timeout: float = 15.0) -> None:
    client = MemaraDifyClient(base_url, api_key, timeout=timeout)
    client.get("/integration/info")


def credentials_from_mapping(credentials: Mapping[str, Any]) -> tuple[str, str]:
    api_key = (credentials.get("api_key") or "").strip()
    base_url = (credentials.get("base_url") or "https://api.memara.io").strip()
    if not api_key:
        raise ValueError("api_key is required")
    return base_url, api_key


def error_payload(exc: BaseException) -> dict[str, Any]:
    if isinstance(exc, MemaraDifyApiError):
        return {
            "error": str(exc),
            "status_code": exc.status_code,
            "details": exc.body,
        }
    return {"error": str(exc)}


def tool_credentials(runtime: Any) -> dict[str, Any]:
    """Best-effort access to provider credentials on Tool runtime."""
    creds = getattr(runtime, "credentials", None)
    if creds is None:
        return {}
    if isinstance(creds, MappingABC):
        return dict(creds)
    return {}

