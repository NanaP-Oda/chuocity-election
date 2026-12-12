"""非公開の Cloud Run（認証あり）に、mcp/test_client.py と同じ呼び出しを流す

gcloud の ID トークン（運営者の Google アカウント）を Authorization に付けるだけで、中身は test_client.py のまま。
使い方（venv_mcp の Python で）:
  python -X utf8 deploy/test_private.py https://<リビジョンのURL>/mcp [--md out.md]
"""
from __future__ import annotations

import shutil
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "mcp"))

import test_client  # noqa: E402
from mcp import Client  # noqa: E402
from mcp.client.streamable_http import streamable_http_client  # noqa: E402
from mcp.shared._httpx_utils import create_mcp_http_client  # noqa: E402


def id_token() -> str:
    gcloud = shutil.which("gcloud") or shutil.which("gcloud.cmd")
    return subprocess.run([gcloud, "auth", "print-identity-token"], check=True, capture_output=True, text=True).stdout.strip()


TOKEN = id_token()


def authed_client(url: str) -> Client:
    http = create_mcp_http_client(headers={"Authorization": f"Bearer {TOKEN}"})
    return Client(streamable_http_client(url, http_client=http))


test_client.Client = authed_client

if __name__ == "__main__":
    import argparse
    import asyncio

    ap = argparse.ArgumentParser()
    ap.add_argument("url")
    ap.add_argument("--md", default=None)
    a = ap.parse_args()
    asyncio.run(test_client.main(a.url, a.md))
