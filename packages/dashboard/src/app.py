#!/usr/bin/env python3
"""Nixron dashboard — scaffold UI + JSON API."""

from __future__ import annotations

import argparse
import json
import os
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlparse

DOMAIN = os.environ.get("NIXRON_DOMAIN", "example.com")
DASH_HOST = os.environ.get("NIXRON_DASHBOARD_HOST", f"my.{DOMAIN}")
VERSION = "0.1.0-full-scaffold"

HTML = f"""<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8"/>
  <meta name="viewport" content="width=device-width, initial-scale=1"/>
  <title>Nixron</title>
  <style>
    :root {{ font-family: system-ui, sans-serif; color: #e8eef7; background: #0b1220; }}
    body {{ margin: 0; padding: 2rem; max-width: 52rem; }}
    h1 {{ letter-spacing: 0.04em; }}
    .card {{ background: #141c2e; border: 1px solid #243049; border-radius: 12px; padding: 1.25rem; margin: 1rem 0; }}
    a {{ color: #7dd3fc; }}
    code {{ background: #0b1220; padding: 0.15rem 0.4rem; border-radius: 4px; }}
    .muted {{ color: #93a4bd; }}
  </style>
</head>
<body>
  <h1>Nixron</h1>
  <p class="muted">NixOS-native app platform — full-surface scaffold {VERSION}</p>
  <div class="card">
    <strong>Dashboard host</strong>
    <div><code>{DASH_HOST}</code></div>
  </div>
  <div class="card">
    <strong>API</strong>
    <ul>
      <li><a href="/api/health"><code>/api/health</code></a></li>
      <li><a href="/api/platform"><code>/api/platform</code></a></li>
      <li><a href="/api/catalog"><code>/api/catalog</code></a></li>
    </ul>
  </div>
  <div class="card">
    <strong>Status</strong>
    <p class="muted">Proxy, identity, mail, backup, firewall, and app modules are declared in the flake.
    Wire runtime OIDC, mail stack, and store install flow next.</p>
  </div>
</body>
</html>
"""

CATALOG = {
    "version": 1,
    "apps": [
        {"id": "nextcloud", "name": "Nextcloud", "status": "wired"},
        {"id": "vaultwarden", "name": "Vaultwarden", "status": "wired"},
        {"id": "wordpress", "name": "WordPress", "status": "scaffold"},
        {"id": "gitea", "name": "Gitea", "status": "wired"},
        {"id": "immich", "name": "Immich", "status": "scaffold"},
    ],
}


class Handler(BaseHTTPRequestHandler):
    data_dir: Path = Path("/var/lib/nixron")

    def log_message(self, fmt: str, *args) -> None:
        print(f"nixron-dashboard: {self.address_string()} {fmt % args}")

    def _json(self, code: int, payload: object) -> None:
        body = json.dumps(payload, indent=2).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def _html(self, code: int, body: str) -> None:
        data = body.encode()
        self.send_response(code)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self) -> None:  # noqa: N802
        path = urlparse(self.path).path
        if path in ("/", "/index.html"):
            self._html(200, HTML)
            return
        if path == "/api/health":
            self._json(200, {"ok": True, "version": VERSION})
            return
        if path == "/api/platform":
            platform_path = Path("/etc/nixron/platform.json")
            if platform_path.is_file():
                self._json(200, json.loads(platform_path.read_text()))
            else:
                self._json(
                    200,
                    {
                        "domain": DOMAIN,
                        "dashboard": DASH_HOST,
                        "dataDir": str(self.data_dir),
                        "version": VERSION,
                    },
                )
            return
        if path == "/api/catalog":
            self._json(200, CATALOG)
            return
        self._json(404, {"error": "not_found", "path": path})


def main() -> None:
    parser = argparse.ArgumentParser(description="Nixron dashboard")
    parser.add_argument("--listen", default="127.0.0.1:8080")
    parser.add_argument("--data-dir", default="/var/lib/nixron")
    args = parser.parse_args()
    host, port_s = args.listen.rsplit(":", 1)
    port = int(port_s)
    Handler.data_dir = Path(args.data_dir)
    server = ThreadingHTTPServer((host, port), Handler)
    print(f"nixron-dashboard listening on http://{host}:{port}")
    server.serve_forever()


if __name__ == "__main__":
    main()
