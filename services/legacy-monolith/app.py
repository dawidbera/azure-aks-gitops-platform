"""Legacy monolith HTTP service for Strangler-Fig migration verification."""

from __future__ import annotations

import json
import os
import threading
import time
import uuid
from datetime import datetime, timezone
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from typing import Any


class LegacyState:
    """Thread-safe in-memory state and Prometheus counters for the legacy monolith."""

    def __init__(self, version: str = "1.0.0-legacy") -> None:
        self.version = version
        self.lock = threading.Lock()
        self.orders: dict[str, dict[str, str]] = {
            "123": {"order_id": "123", "status": "confirmed", "served_by": "legacy"}
        }
        self.req_counts: dict[tuple[str, str, int], int] = {}
        self.duration_sum_sec = 0.0
        self.duration_count = 0

    def record_request(self, method: str, path: str, status: int, elapsed_sec: float) -> None:
        normalized = "/api/orders/{id}" if path.startswith("/api/orders/") and len(path) > len("/api/orders/") else path
        with self.lock:
            key = (method, normalized, status)
            self.req_counts[key] = self.req_counts.get(key, 0) + 1
            self.duration_sum_sec += elapsed_sec
            self.duration_count += 1

    def render_metrics(self) -> str:
        lines = [
            "# HELP http_requests_total Total number of HTTP requests processed.",
            "# TYPE http_requests_total counter",
        ]
        with self.lock:
            for (method, path, status), count in sorted(self.req_counts.items()):
                lines.append(
                    f'http_requests_total{{method="{method}",path="{path}",status="{status}"}} {count}'
                )
            lines.extend(
                [
                    "# HELP http_request_duration_seconds HTTP request latency in seconds.",
                    "# TYPE http_request_duration_seconds summary",
                    f"http_request_duration_seconds_sum {self.duration_sum_sec:.6f}",
                    f"http_request_duration_seconds_count {self.duration_count}",
                ]
            )
        return "\n".join(lines) + "\n"


def make_handler(state: LegacyState) -> type[BaseHTTPRequestHandler]:
    """Create a request handler class bound to shared LegacyState."""

    class LegacyHandler(BaseHTTPRequestHandler):
        protocol_version = "HTTP/1.1"

        def log_message(self, format: str, *args: Any) -> None:  # noqa: A002
            return

        def _send_json(self, status: int, payload: dict[str, Any], extra_headers: dict[str, str] | None = None) -> None:
            body = json.dumps(payload).encode("utf-8")
            self.send_response(status)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(body)))
            if extra_headers:
                for k, v in extra_headers.items():
                    self.send_header(k, v)
            self.end_headers()
            self.wfile.write(body)

        def _send_text(self, status: int, text: str) -> None:
            body = text.encode("utf-8")
            self.send_response(status)
            self.send_header("Content-Type", "text/plain; version=0.0.4; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def do_GET(self) -> None:  # noqa: N802
            start = time.monotonic()
            status_code = HTTPStatus.OK
            path = self.path.split("?", 1)[0]

            if path == "/healthz":
                self._send_json(status_code, {"status": "ok", "service": "legacy-monolith"})
            elif path == "/readyz":
                self._send_json(status_code, {"ready": True, "version": state.version})
            elif path == "/metrics":
                self._send_text(status_code, state.render_metrics())
                return
            elif path.startswith("/api/orders/"):
                order_id = path[len("/api/orders/") :]
                if not order_id or "/" in order_id:
                    status_code = HTTPStatus.BAD_REQUEST
                    self._send_json(status_code, {"error": "invalid order id"}, {"X-Served-By": "legacy"})
                else:
                    with state.lock:
                        order = state.orders.get(
                            order_id,
                            {"order_id": order_id, "status": "confirmed", "served_by": "legacy"},
                        )
                    self._send_json(status_code, order, {"X-Served-By": "legacy"})
            else:
                status_code = HTTPStatus.NOT_FOUND
                self._send_json(status_code, {"error": "not found"})

            state.record_request("GET", path, int(status_code), time.monotonic() - start)

        def do_POST(self) -> None:  # noqa: N802
            start = time.monotonic()
            path = self.path.split("?", 1)[0]
            content_len = int(self.headers.get("Content-Length", "0") or "0")
            if content_len > 0:
                _ = self.rfile.read(content_len)

            if path == "/api/orders":
                order_id = f"leg-{uuid.uuid4().hex[:12]}"
                created_at = datetime.now(timezone.utc).isoformat()
                with state.lock:
                    state.orders[order_id] = {
                        "order_id": order_id,
                        "status": "created",
                        "served_by": "legacy",
                    }
                status_code = HTTPStatus.CREATED
                self._send_json(
                    status_code,
                    {"order_id": order_id, "created_at": created_at, "served_by": "legacy"},
                    {"X-Served-By": "legacy"},
                )
            else:
                status_code = HTTPStatus.NOT_FOUND
                self._send_json(status_code, {"error": "not found"})

            state.record_request("POST", path, int(status_code), time.monotonic() - start)

    return LegacyHandler


def create_server(host: str = "0.0.0.0", port: int = 8080, version: str | None = None) -> ThreadingHTTPServer:
    """Create a configured ThreadingHTTPServer for legacy-monolith."""
    resolved_version = version or os.getenv("APP_VERSION", "1.0.0-legacy")
    state = LegacyState(version=resolved_version)
    return ThreadingHTTPServer((host, port), make_handler(state))


if __name__ == "__main__":
    listen_port = int(os.getenv("PORT", "8080"))
    server = create_server(port=listen_port)
    print(f"legacy-monolith listening on :{listen_port}", flush=True)
    server.serve_forever()
