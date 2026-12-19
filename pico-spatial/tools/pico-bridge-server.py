#!/usr/bin/env python3
"""
Zero-dependency Mac -> PICO Space Pro LAN pairing bridge for GoldenMountainSpatial.

- Reads sanitized quota snapshots from ~/.config/agy-fsd-dial/quota_snapshot.json
  (emitted by `Scripts/agent-hub-sync.py`), or emits realistic multi-agent demo data with `--demo`.
- NEVER reads or exposes any agent OAuth token, cookie, or API key.
- Advertises `_goldenmountain._tcp.local.` via macOS `dns-sd` when available.
- Uses a 6-digit pairing PIN exchanged for a random Bearer token.

Endpoints:
  GET  /api/v1/health
  POST /api/v1/pair/confirm   {"pin": "123456", "deviceName": "PICO Space Pro"}
  GET  /api/v1/snapshot       (Authorization: Bearer <token>)
"""
from __future__ import annotations

import argparse
import hmac
import json
import math
import os
import secrets
import shutil
import socket
import subprocess
import sys
import time
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from typing import Any

DEFAULT_SNAPSHOT = os.path.expanduser("~/.config/agy-fsd-dial/quota_snapshot.json")
MDNS_SERVICE_TYPE = "_goldenmountain._tcp"


def detect_lan_ip() -> str:
    try:
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
            s.connect(("8.8.8.8", 80))
            return s.getsockname()[0]
    except OSError:
        return "127.0.0.1"


def build_demo_snapshot(elapsed: float) -> dict[str, Any]:
    now_iso = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")

    def group(gid: str, provider: str, name: str, short_code: str, phase: float) -> dict[str, Any]:
        s = 0.52 + 0.40 * math.sin(elapsed * 0.14 + phase)
        w = 0.65 + 0.25 * math.cos(elapsed * 0.05 + phase)
        return {
            "id": gid,
            "provider": provider,
            "displayName": name,
            "shortCode": short_code,
            "updatedAt": now_iso,
            "sprintBucket": {
                "bucketId": f"{gid}-5h",
                "window": "5h",
                "remainingFraction": round(max(0.05, min(1.0, s)), 4),
                "resetInSeconds": 9840.0,
            },
            "weeklyBucket": {
                "bucketId": f"{gid}-7d",
                "window": "7d",
                "remainingFraction": round(max(0.10, min(1.0, w)), 4),
                "resetInSeconds": 345600.0,
            },
        }

    return {
        "timestamp": now_iso,
        "sourceLabel": "mac_bridge_demo",
        "isSynthetic": True,
        "planTier": "Demo Bridge",
        "useG1Credits": False,
        "parseSchema": "gmt-v1-demo",
        "valid": True,
        "groups": [
            group("gemini", "antigravity", "Antigravity (AGY)", "AGY", 0.0),
            group("claude", "claude", "Claude Code", "CLAUDE", 1.1),
            group("codex", "codex", "Codex CLI", "CODEX", 2.2),
            group("grok", "grok", "Grok", "GROK", 3.3),
            group("workbuddy", "workbuddy", "WorkBuddy", "WB", 4.4),
        ],
    }


def load_live_snapshot(path: str) -> dict[str, Any]:
    if not os.path.isfile(path):
        return {
            "timestamp": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "sourceLabel": "mac_bridge_live",
            "isSynthetic": False,
            "planTier": "Offline",
            "valid": False,
            "invalidReason": f"snapshot_not_found:{path}",
            "groups": [],
        }
    with open(path, "r", encoding="utf-8") as f:
        data = json.load(f)
    # Strip any email/account field defensively unless explicitly kept; no secrets exist in snapshot schema.
    data.pop("accountEmail", None)
    return data


def make_handler(state: dict[str, Any]):
    class BridgeHandler(BaseHTTPRequestHandler):
        def log_message(self, format: str, *args: Any) -> None:  # noqa: A002
            sys.stdout.write(f"[pico-bridge] {self.address_string()} - {format % args}\n")
            sys.stdout.flush()

        def _send_json(self, code: int, payload: dict[str, Any]) -> None:
            raw = json.dumps(payload, ensure_ascii=False).encode("utf-8")
            self.send_response(code)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(raw)))
            self.end_headers()
            self.wfile.write(raw)

        def do_GET(self) -> None:  # noqa: N802
            if self.path == "/api/v1/health":
                self._send_json(
                    200,
                    {
                        "ok": True,
                        "service": "goldenmountain-pico-bridge",
                        "mode": "demo" if state["demo"] else "live",
                        "macName": state["mac_name"],
                    },
                )
                return

            if self.path == "/api/v1/snapshot":
                auth = self.headers.get("Authorization", "")
                if not any(hmac.compare_digest(auth, f"Bearer {tok}") for tok in state["tokens"]):
                    self._send_json(401, {"ok": False, "error": "unauthorized"})
                    return
                if state["demo"]:
                    elapsed = time.monotonic() - state["start_time"]
                    self._send_json(200, build_demo_snapshot(elapsed))
                else:
                    self._send_json(200, load_live_snapshot(state["snapshot_path"]))
                return

            self._send_json(404, {"ok": False, "error": "not_found"})

        def do_POST(self) -> None:  # noqa: N802
            if self.path != "/api/v1/pair/confirm":
                self._send_json(404, {"ok": False, "error": "not_found"})
                return
            length = int(self.headers.get("Content-Length", "0") or "0")
            body = self.rfile.read(min(length, 4096)).decode("utf-8", errors="replace")
            try:
                payload = json.loads(body or "{}")
            except json.JSONDecodeError:
                self._send_json(400, {"ok": False, "error": "invalid_json"})
                return

            pin = str(payload.get("pin", "")).strip()
            if not hmac.compare_digest(pin, state["pin"]):
                self._send_json(403, {"ok": False, "error": "invalid_pin"})
                return

            token = secrets.token_urlsafe(32)
            state["tokens"].add(token)
            self._send_json(
                200,
                {
                    "ok": True,
                    "token": token,
                    "macName": state["mac_name"],
                },
            )

    return BridgeHandler


def start_mdns(mac_name: str, port: int) -> subprocess.Popen[bytes] | None:
    dns_sd = shutil.which("dns-sd")
    if not dns_sd:
        return None
    try:
        return subprocess.Popen(
            [dns_sd, "-R", mac_name, MDNS_SERVICE_TYPE, "local", str(port)],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
    except OSError:
        return None


def main() -> int:
    parser = argparse.ArgumentParser(description="GoldenMountain Mac -> PICO Space Pro LAN bridge")
    parser.add_argument("--host", default="0.0.0.0", help="Bind address (default: 0.0.0.0)")
    parser.add_argument("--port", type=int, default=18765, help="Bind port (default: 18765)")
    parser.add_argument("--snapshot", default=DEFAULT_SNAPSHOT, help="Path to quota_snapshot.json")
    parser.add_argument("--demo", action="store_true", help="Serve synthetic multi-agent demo data")
    parser.add_argument("--pin", default="", help="Optional fixed 6-digit PIN (otherwise random)")
    parser.add_argument("--no-mdns", action="store_true", help="Disable macOS dns-sd advertising")
    args = parser.parse_args()

    pin = args.pin.strip() or f"{secrets.randbelow(1_000_000):06d}"
    mac_name = socket.gethostname()
    lan_ip = detect_lan_ip()

    state: dict[str, Any] = {
        "demo": args.demo,
        "snapshot_path": os.path.expanduser(args.snapshot),
        "pin": pin,
        "tokens": set(),
        "token": "",
        "mac_name": mac_name,
        "start_time": time.monotonic(),
    }

    server = ThreadingHTTPServer((args.host, args.port), make_handler(state))
    actual_port = server.server_address[1]
    mdns_proc = None if args.no_mdns else start_mdns(mac_name, actual_port)

    qr_payload = json.dumps(
        {
            "host": lan_ip,
            "port": actual_port,
            "url": f"http://{lan_ip}:{actual_port}",
            "pin": pin,
            "mode": "demo" if args.demo else "live",
        },
        ensure_ascii=False,
    )

    print("=== GoldenMountain PICO Bridge ===", flush=True)
    print(f"Mode     : {'DEMO' if args.demo else 'LIVE (' + state['snapshot_path'] + ')'}", flush=True)
    print(f"URL      : http://{lan_ip}:{actual_port}", flush=True)
    print(f"mDNS     : {MDNS_SERVICE_TYPE}.local ({'active' if mdns_proc else 'unavailable'})", flush=True)
    print(f"Pair PIN : {pin}", flush=True)
    print(f"QR Data  : {qr_payload}", flush=True)
    print("Press Ctrl+C to stop.", flush=True)

    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        if mdns_proc is not None:
            mdns_proc.terminate()
        server.server_close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
