#!/usr/bin/env python3
"""Tiny write-only secrets API for Hermes, used by the HermesVoice app.

  GET    /secrets          -> {"names": ["GITHUB_TOKEN", ...]}   (names only, never values)
  PUT    /secrets/<NAME>   body {"value": "..."}  -> sets/replaces it in ~/.hermes/.env
  DELETE /secrets/<NAME>   -> removes it
  GET    /health           -> {"ok": true}  (no auth)

Auth: "Authorization: Bearer <API_SERVER_KEY>" (the same key as the Hermes API server).
After a change the hermes-gateway service is restarted so Hermes picks up the new value.
Standard library only, so it needs nothing installed.
"""
from __future__ import annotations

import hmac
import json
import os
import re
import subprocess
import tempfile
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

ENV_FILE = Path(os.environ.get("HERMES_ENV_FILE", Path.home() / ".hermes" / ".env"))
HOST = os.environ.get("SECRETS_HOST", "0.0.0.0")
PORT = int(os.environ.get("SECRETS_PORT", "8643"))
NAME_RE = re.compile(r"^[A-Z][A-Z0-9_]{1,63}$")
# The app must not be able to lock itself out or reconfigure the API server.
PROTECTED = {"API_SERVER_KEY", "API_SERVER_ENABLED", "API_SERVER_HOST", "API_SERVER_PORT"}
MAX_VALUE = 8192


def read_lines() -> list[str]:
    return ENV_FILE.read_text().splitlines() if ENV_FILE.exists() else []


def parse(lines: list[str]) -> dict[str, str]:
    out = {}
    for line in lines:
        m = re.match(r"^([A-Za-z_][A-Za-z0-9_]*)=(.*)$", line)
        if m:
            out[m.group(1)] = m.group(2)
    return out


def write_lines(lines: list[str]) -> None:
    ENV_FILE.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=ENV_FILE.parent, prefix=".env.")
    with os.fdopen(fd, "w") as f:
        f.write("\n".join(lines) + "\n")
    os.chmod(tmp, 0o600)
    os.replace(tmp, ENV_FILE)


def quote(value: str) -> str:
    if re.fullmatch(r"[A-Za-z0-9_\-.:/@+,=]*", value):
        return value
    return '"' + value.replace("\\", "\\\\").replace('"', '\\"') + '"'


def set_secret(name: str, value: str | None) -> None:
    lines = [l for l in read_lines() if not re.match(rf"^{name}=", l)]
    if value is not None:
        lines.append(f"{name}={quote(value)}")
    write_lines(lines)


def restart_gateway() -> str:
    r = subprocess.run(["sudo", "-n", "systemctl", "restart", "hermes-gateway"],
                       capture_output=True, text=True, timeout=30)
    return "restarted" if r.returncode == 0 else "saved; restart failed (run: sudo systemctl restart hermes-gateway)"


class Handler(BaseHTTPRequestHandler):
    server_version = "hermes-secrets/1"

    def _send(self, code: int, body: dict) -> None:
        data = json.dumps(body).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def _authorized(self) -> bool:
        key = parse(read_lines()).get("API_SERVER_KEY", "").strip('"')
        got = self.headers.get("Authorization", "")
        return bool(key) and hmac.compare_digest(got, f"Bearer {key}")

    def _name(self) -> str | None:
        parts = self.path.split("?")[0].strip("/").split("/")
        if len(parts) == 2 and parts[0] == "secrets" and NAME_RE.match(parts[1]):
            return parts[1]
        return None

    def do_GET(self):
        if self.path == "/health":
            return self._send(200, {"ok": True})
        if not self._authorized():
            return self._send(401, {"error": "unauthorized"})
        if self.path.split("?")[0].rstrip("/") == "/secrets":
            env = parse(read_lines())
            names = sorted(k for k, v in env.items() if v and k not in PROTECTED)
            return self._send(200, {"names": names})
        self._send(404, {"error": "not found"})

    def do_PUT(self):
        if not self._authorized():
            return self._send(401, {"error": "unauthorized"})
        name = self._name()
        if not name or name in PROTECTED:
            return self._send(400, {"error": "invalid or protected name"})
        length = int(self.headers.get("Content-Length", "0"))
        if length <= 0 or length > MAX_VALUE + 64:
            return self._send(400, {"error": "bad body"})
        try:
            value = json.loads(self.rfile.read(length))["value"]
        except (ValueError, KeyError, TypeError):
            return self._send(400, {"error": "body must be {\"value\": \"...\"}"})
        if not isinstance(value, str) or not value or len(value) > MAX_VALUE or "\n" in value:
            return self._send(400, {"error": "value must be a non-empty single-line string"})
        set_secret(name, value)
        self._send(200, {"ok": True, "name": name, "gateway": restart_gateway()})

    def do_DELETE(self):
        if not self._authorized():
            return self._send(401, {"error": "unauthorized"})
        name = self._name()
        if not name or name in PROTECTED:
            return self._send(400, {"error": "invalid or protected name"})
        set_secret(name, None)
        self._send(200, {"ok": True, "name": name, "gateway": restart_gateway()})

    def log_message(self, fmt, *args):  # never log bodies; method + path only
        print(f"{self.address_string()} {self.command} {self.path.split('?')[0]}", flush=True)


if __name__ == "__main__":
    print(f"hermes-secrets on {HOST}:{PORT}, env file {ENV_FILE}", flush=True)
    ThreadingHTTPServer((HOST, PORT), Handler).serve_forever()
