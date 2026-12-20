"""Unit tests for legacy-monolith HTTP endpoints."""

from __future__ import annotations

import json
import sys
import threading
import urllib.request
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from app import create_server  # noqa: E402


@pytest.fixture()
def base_url():
    server = create_server(host="127.0.0.1", port=0, version="1.0.0-test")
    port = server.server_address[1]
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    yield f"http://127.0.0.1:{port}"
    server.shutdown()
    server.server_close()


def test_healthz_and_readyz(base_url: str) -> None:
    with urllib.request.urlopen(f"{base_url}/healthz") as resp:
        assert resp.status == 200
        body = json.loads(resp.read().decode("utf-8"))
        assert body == {"status": "ok", "service": "legacy-monolith"}

    with urllib.request.urlopen(f"{base_url}/readyz") as resp:
        assert resp.status == 200
        body = json.loads(resp.read().decode("utf-8"))
        assert body == {"ready": True, "version": "1.0.0-test"}


def test_orders_and_metrics(base_url: str) -> None:
    req = urllib.request.Request(f"{base_url}/api/orders", data=b"{}", method="POST")
    with urllib.request.urlopen(req) as resp:
        assert resp.status == 201
        assert resp.headers.get("X-Served-By") == "legacy"
        created = json.loads(resp.read().decode("utf-8"))
        order_id = created["order_id"]

    with urllib.request.urlopen(f"{base_url}/api/orders/{order_id}") as resp:
        assert resp.status == 200
        assert resp.headers.get("X-Served-By") == "legacy"
        fetched = json.loads(resp.read().decode("utf-8"))
        assert fetched["order_id"] == order_id
        assert fetched["served_by"] == "legacy"

    with urllib.request.urlopen(f"{base_url}/metrics") as resp:
        assert resp.status == 200
        metrics_text = resp.read().decode("utf-8")
        assert "http_requests_total" in metrics_text
        assert "http_request_duration_seconds_count" in metrics_text
