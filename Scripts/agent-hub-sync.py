#!/usr/bin/env python3
"""
GoldenMountainToken Multi-Agent Quota Sync Hub (日照金山多 Agent 算力合流同步器).

Pulls live quota from installed agent tools on macOS and merges all active providers
into ~/.config/agy-fsd-dial/quota_snapshot.json so each desktop mountain can bind to
a different agent (Antigravity, Claude, Codex, Grok, WorkBuddy, Cursor, Copilot, etc.).

Connectors (executed according to --flavor):
  1. CodexBar CLI (`codexbar usage --format json`)   -> Claude, Codex, Grok, Antigravity, Cursor, Copilot
  2. usage-cli (`usage status --json`)               -> Claude, Codex, Antigravity, Grok
  3. Codex local session rollout logs (~/.codex/sessions/**/rollout-*.jsonl) -> Zero-login Codex 5h/7d fallback
  4. Antigravity legacy local server (< 2.34 / IDE) + official `agy` CLI statusLine PTY fallback
  5. Passive statusLine providers already written to ~/.config/agy-fsd-dial/providers/*.json
     (Claude Code, WorkBuddy / CodeBuddy Code, Antigravity CLI, or custom scripts)

Also automatically inherits the active macOS System Proxy (`scutil --proxy`) so GUI
refresh buttons and LaunchAgents work behind Clash/Surge/etc. without TUN mode.
"""
import argparse
import fcntl
import glob
import importlib.util
import json
import os
import pty
import re
import select
import shutil
import signal
import ssl
import struct
import subprocess
import sys
import termios
import time
import urllib.request
from datetime import datetime, timezone

CFG_DIR = os.path.expanduser("~/.config/agy-fsd-dial")
PROVIDERS_DIR = os.path.join(CFG_DIR, "providers")
DEST_SNAPSHOT = os.path.join(CFG_DIR, "quota_snapshot.json")
LOCK_FILE = os.path.join(CFG_DIR, ".sync.lock")

METADATA_BODY = {
    "metadata": {
        "ideName": "antigravity",
        "extensionName": "antigravity",
        "ideVersion": "unknown",
        "locale": "en",
    }
}
QUOTA_SUMMARY_PATH = "/exa.language_server_pb.LanguageServerService/RetrieveUserQuotaSummary"
USER_STATUS_PATH = "/exa.language_server_pb.LanguageServerService/GetUserStatus"

# Flavor -> which provider connectors should be active
FLAVOR_PROVIDERS = {
    "universal": {"antigravity", "claude", "codex", "grok", "workbuddy", "codexbar", "usage_cli"},
    "all": {"antigravity", "claude", "codex", "grok", "workbuddy", "codexbar", "usage_cli"},
    "antigravity": {"antigravity"},
    "claude": {"claude", "codexbar", "usage_cli"},
    "codex": {"codex", "codexbar", "usage_cli"},
    "grok": {"grok", "codexbar", "usage_cli"},
    "workbuddy": {"workbuddy"},
}


def now_iso() -> str:
    return datetime.now(timezone.utc).isoformat().replace("+00:00", "Z")


def to_float(val):
    if isinstance(val, bool) or val is None:
        return None
    if isinstance(val, (int, float)):
        return float(val)
    if isinstance(val, str):
        try:
            return float(val)
        except ValueError:
            return None
    return None


def clamp01(val: float) -> float:
    return max(0.0, min(1.0, float(val)))


def to_iso_time(val):
    if val is None:
        return None
    if isinstance(val, (int, float)) and not isinstance(val, bool):
        ts = float(val)
        if ts <= 0:
            return None
        if ts > 1e11:
            ts /= 1000.0
        return datetime.fromtimestamp(ts, tz=timezone.utc).isoformat().replace("+00:00", "Z")
    if isinstance(val, str) and val.strip():
        return val.strip()
    return None


def write_json_atomic(path: str, payload: dict) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = f"{path}.tmp.{os.getpid()}"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(payload, f, ensure_ascii=False)
    os.replace(tmp, path)


def _load_bridge_merger():
    here = os.path.dirname(os.path.abspath(__file__))
    for cand in (
        os.path.join(here, "agent-statusline-bridge.py"),
        os.path.join(CFG_DIR, "agent-statusline-bridge.py"),
    ):
        if os.path.isfile(cand):
            spec = importlib.util.spec_from_file_location("_gmt_bridge", cand)
            mod = importlib.util.module_from_spec(spec)
            spec.loader.exec_module(mod)
            return mod.merge_all_providers
    return None


def merge_providers() -> bool:
    merger = _load_bridge_merger()
    if merger:
        return merger(DEST_SNAPSHOT, PROVIDERS_DIR)
    return False


def detect_macos_system_proxies() -> dict:
    """Read active macOS System Proxy via scutil --proxy for GUI/LaunchAgent subprocesses."""
    env = {}
    scutil_bin = "/usr/sbin/scutil" if os.path.exists("/usr/sbin/scutil") else (shutil.which("scutil") or "")
    if not scutil_bin:
        return env
    try:
        out = subprocess.check_output([scutil_bin, "--proxy"], text=True, stderr=subprocess.DEVNULL, timeout=2.0)
    except Exception:
        return env

    kv = {}
    for line in out.splitlines():
        m = re.match(r"^\s*([A-Za-z0-9_]+)\s*:\s*(.+?)\s*$", line)
        if m:
            kv[m.group(1)] = m.group(2)

    if kv.get("HTTPSEnable") == "1" and kv.get("HTTPSProxy") and kv.get("HTTPSPort"):
        url = f"http://{kv['HTTPSProxy']}:{kv['HTTPSPort']}"
        env["HTTPS_PROXY"] = url
        env["https_proxy"] = url
    if kv.get("HTTPEnable") == "1" and kv.get("HTTPProxy") and kv.get("HTTPPort"):
        url = f"http://{kv['HTTPProxy']}:{kv['HTTPPort']}"
        env["HTTP_PROXY"] = url
        env["http_proxy"] = url
    if kv.get("SOCKSEnable") == "1" and kv.get("SOCKSProxy") and kv.get("SOCKSPort"):
        url = f"socks5://{kv['SOCKSProxy']}:{kv['SOCKSPort']}"
        env["ALL_PROXY"] = url
        env["all_proxy"] = url
        env.setdefault("HTTPS_PROXY", url)
        env.setdefault("https_proxy", url)
        env.setdefault("HTTP_PROXY", url)
        env.setdefault("http_proxy", url)

    if env:
        env["NO_PROXY"] = "127.0.0.1,localhost"
        env["no_proxy"] = "127.0.0.1,localhost"
    return env


def build_subprocess_env() -> dict:
    env = dict(os.environ)
    extra_paths = [
        os.path.expanduser("~/.local/bin"),
        "/opt/homebrew/bin",
        "/usr/local/bin",
        "/Applications/CodexBar.app/Contents/Helpers",
    ]
    env["PATH"] = ":".join(extra_paths) + ":" + env.get("PATH", "")
    for k, v in detect_macos_system_proxies().items():
        env.setdefault(k, v)
    return env


def find_executable(names, extra_paths=()):
    for path in extra_paths:
        expanded = os.path.expanduser(path)
        if expanded and os.path.isfile(expanded) and os.access(expanded, os.X_OK):
            return expanded
    for name in names:
        found = shutil.which(name)
        if found:
            return found
    return ""


# ---------------------------------------------------------------------------
# Connector 1: CodexBar CLI (`codexbar usage --format json`)
# ---------------------------------------------------------------------------

def _window_label_from_minutes(window_minutes, default_label: str) -> str:
    mins = to_float(window_minutes)
    if mins is None:
        return default_label
    if mins >= 1440 * 3:
        return "7d"
    return "5h"


def parse_codexbar_entries(entries, allowed_providers=None) -> list:
    """Convert CodexBar JSON usage entries into normalized per-provider docs."""
    if isinstance(entries, dict):
        entries = entries.get("providers") or [entries]
    if not isinstance(entries, list):
        return []

    pretty_names = {
        "claude": "Claude",
        "codex": "Codex",
        "grok": "Grok",
        "antigravity": "Antigravity",
        "cursor": "Cursor",
        "copilot": "GitHub Copilot",
        "gemini": "Gemini",
    }

    docs = []
    for item in entries:
        if not isinstance(item, dict):
            continue
        prov = str(item.get("provider") or item.get("id") or "").strip().lower()
        if not prov:
            continue
        if allowed_providers and prov not in allowed_providers:
            continue
        usage = item.get("usage")
        if not isinstance(usage, dict):
            continue

        buckets = []
        primary = usage.get("primary")
        if isinstance(primary, dict):
            used = to_float(primary.get("usedPercent"))
            rem = to_float(primary.get("remainingPercent"))
            frac = (rem / 100.0) if rem is not None else ((1.0 - used / 100.0) if used is not None else None)
            if frac is not None:
                win = _window_label_from_minutes(primary.get("windowMinutes"), "5h")
                b = {"bucketId": f"{prov}-{win}", "window": win, "remainingFraction": clamp01(frac)}
                rt = to_iso_time(primary.get("resetsAt") or primary.get("resetTime"))
                if rt:
                    b["resetTime"] = rt
                buckets.append(b)

        secondary = usage.get("secondary")
        if isinstance(secondary, dict):
            used = to_float(secondary.get("usedPercent"))
            rem = to_float(secondary.get("remainingPercent"))
            frac = (rem / 100.0) if rem is not None else ((1.0 - used / 100.0) if used is not None else None)
            if frac is not None:
                win = _window_label_from_minutes(secondary.get("windowMinutes"), "7d")
                b = {"bucketId": f"{prov}-{win}", "window": win, "remainingFraction": clamp01(frac)}
                rt = to_iso_time(secondary.get("resetsAt") or secondary.get("resetTime"))
                if rt:
                    b["resetTime"] = rt
                buckets.append(b)

        if not buckets:
            continue

        ts = to_iso_time(usage.get("updatedAt")) or now_iso()
        ident = usage.get("identity") if isinstance(usage.get("identity"), dict) else {}
        email = ident.get("accountEmail") or item.get("accountEmail")
        plan = ident.get("loginMethod") or item.get("plan") or pretty_names.get(prov, prov.capitalize())
        display = pretty_names.get(prov, prov.capitalize())
        gid = "gemini" if prov == "antigravity" else prov

        docs.append({
            "provider": prov,
            "source": "codexbar",
            "displayName": display,
            "updatedAt": ts,
            "accountEmail": email,
            "planTier": str(plan),
            "groups": [
                {
                    "id": gid,
                    "provider": prov,
                    "displayName": display,
                    "updatedAt": ts,
                    "buckets": buckets,
                }
            ],
        })
    return docs


def sync_via_codexbar(flavor: str, debug: bool = False) -> list:
    cb_bin = find_executable(
        ["codexbar", "CodexBarCLI"],
        extra_paths=(
            "/opt/homebrew/bin/codexbar",
            "/usr/local/bin/codexbar",
            "/Applications/CodexBar.app/Contents/Helpers/CodexBarCLI",
            "~/.local/bin/codexbar",
        ),
    )
    if not cb_bin:
        return []

    cmd = [cb_bin, "usage", "--format", "json"]
    if flavor in ("claude", "codex", "grok", "antigravity"):
        cmd.extend(["--provider", flavor])

    if debug:
        sys.stderr.write(f"[codexbar] running: {' '.join(cmd)}\n")
    try:
        out = subprocess.check_output(cmd, text=True, stderr=subprocess.DEVNULL, timeout=25.0, env=build_subprocess_env())
        parsed = json.loads(out)
    except Exception as exc:
        if debug:
            sys.stderr.write(f"[codexbar] failed: {exc}\n")
        return []

    allowed = None if flavor in ("universal", "all") else {flavor}
    docs = parse_codexbar_entries(parsed, allowed_providers=allowed)
    synced = []
    for doc in docs:
        prov = doc["provider"]
        write_json_atomic(os.path.join(PROVIDERS_DIR, f"{prov}.json"), doc)
        synced.append(prov)
    return synced


# ---------------------------------------------------------------------------
# Connector 2: usage-cli (`usage status --json`)
# ---------------------------------------------------------------------------

def sync_via_usage_cli(flavor: str, debug: bool = False) -> list:
    usage_bin = find_executable(
        ["usage"],
        extra_paths=("~/.local/bin/usage", "/opt/homebrew/bin/usage", "/usr/local/bin/usage"),
    )
    if not usage_bin:
        return []

    if debug:
        sys.stderr.write(f"[usage-cli] running: {usage_bin} status --json\n")
    try:
        out = subprocess.check_output([usage_bin, "status", "--json"], text=True, stderr=subprocess.DEVNULL, timeout=15.0, env=build_subprocess_env())
        data = json.loads(out)
    except Exception as exc:
        if debug:
            sys.stderr.write(f"[usage-cli] failed: {exc}\n")
        return []

    allowed = None if flavor in ("universal", "all") else {flavor}
    docs = parse_codexbar_entries(data, allowed_providers=allowed)
    synced = []
    for doc in docs:
        prov = doc["provider"]
        write_json_atomic(os.path.join(PROVIDERS_DIR, f"{prov}.json"), doc)
        synced.append(prov)
    return synced


# ---------------------------------------------------------------------------
# Connector 3: Zero-dependency Codex CLI local rollout log reader
# ---------------------------------------------------------------------------

def sync_codex_local_logs(debug: bool = False) -> bool:
    """Read latest Codex CLI rate_limits directly from ~/.codex/sessions/**/rollout-*.jsonl (0 network)."""
    sessions_root = os.path.expanduser("~/.codex/sessions")
    if not os.path.isdir(sessions_root):
        return False

    files = glob.glob(os.path.join(sessions_root, "**", "rollout-*.jsonl"), recursive=True)
    if not files:
        return False
    files.sort(key=lambda p: os.path.getmtime(p), reverse=True)

    for path in files[:8]:
        try:
            with open(path, "rb") as f:
                f.seek(0, os.SEEK_END)
                size = f.tell()
                f.seek(max(0, size - 262144))
                tail = f.read().decode("utf-8", "ignore")
        except Exception:
            continue

        for line in reversed(tail.splitlines()):
            if "rate_limits" not in line:
                continue
            try:
                obj = json.loads(line)
            except Exception:
                continue
            payload = obj.get("payload") if isinstance(obj.get("payload"), dict) else obj
            rl = payload.get("rate_limits")
            if not isinstance(rl, dict):
                continue

            buckets = []
            for key, win_default in (("primary", "5h"), ("secondary", "7d")):
                entry = rl.get(key)
                if not isinstance(entry, dict):
                    continue
                used = to_float(entry.get("used_percent") if entry.get("used_percent") is not None else entry.get("usedPercent"))
                if used is None:
                    continue
                win = _window_label_from_minutes(entry.get("window_minutes") or entry.get("windowMinutes"), win_default)
                b = {
                    "bucketId": f"codex-{win}",
                    "window": win,
                    "remainingFraction": clamp01(1.0 - used / 100.0),
                }
                rt = to_iso_time(entry.get("resets_at") or entry.get("resetsAt"))
                if rt:
                    b["resetTime"] = rt
                buckets.append(b)

            if buckets:
                ts = to_iso_time(obj.get("timestamp")) or datetime.fromtimestamp(os.path.getmtime(path), tz=timezone.utc).isoformat().replace("+00:00", "Z")
                doc = {
                    "provider": "codex",
                    "source": "codex_local_logs",
                    "displayName": "Codex",
                    "updatedAt": ts,
                    "planTier": "Codex CLI",
                    "groups": [
                        {
                            "id": "codex",
                            "provider": "codex",
                            "displayName": "Codex",
                            "updatedAt": ts,
                            "buckets": buckets,
                        }
                    ],
                }
                write_json_atomic(os.path.join(PROVIDERS_DIR, "codex.json"), doc)
                if debug:
                    sys.stderr.write(f"[codex-logs] read rate_limits from {path}\n")
                return True
    return False


# ---------------------------------------------------------------------------
# Connector 4: Antigravity (Legacy Desktop < 2.34 / IDE + official agy CLI)
# ---------------------------------------------------------------------------

def _post_loopback_json(scheme: str, port: int, path: str, csrf: str, body: dict, timeout: float = 2.5):
    url = f"{scheme}://127.0.0.1:{port}{path}"
    req = urllib.request.Request(
        url,
        data=json.dumps(body).encode("utf-8"),
        method="POST",
        headers={
            "Content-Type": "application/json",
            "Connect-Protocol-Version": "1",
            "X-Codeium-Csrf-Token": csrf,
        },
    )
    handlers = [urllib.request.ProxyHandler({})]
    if scheme == "https":
        handlers.append(urllib.request.HTTPSHandler(context=ssl._create_unverified_context()))
    opener = urllib.request.build_opener(*handlers)
    try:
        with opener.open(req, timeout=timeout) as resp:
            raw = resp.read()
            if resp.status != 200 or not raw:
                return None
            return json.loads(raw.decode("utf-8", "ignore"))
    except Exception:
        return None


def _parse_user_status_groups(us: dict, ts: str) -> list:
    """Fallback parser for GetUserStatus -> cascadeModelConfigData.clientModelConfigs."""
    if not isinstance(us, dict):
        return []
    user_status = us.get("userStatus") if isinstance(us.get("userStatus"), dict) else us
    cascade = user_status.get("cascadeModelConfigData") if isinstance(user_status, dict) else None
    configs = cascade.get("clientModelConfigs") if isinstance(cascade, dict) else None
    if not isinstance(configs, list) or not configs:
        return []

    grouped = {}
    for cfg in configs:
        if not isinstance(cfg, dict):
            continue
        qi = cfg.get("quotaInfo")
        if not isinstance(qi, dict):
            continue
        frac = to_float(qi.get("remainingFraction"))
        if frac is None:
            continue
        label = str(cfg.get("label") or "Gemini")
        low = label.lower()
        if "flash" in low:
            gid, gname = "gemini_flash", "Gemini Flash"
        elif "claude" in low or "gpt" in low or "3p" in low or "sonnet" in low or "opus" in low:
            gid, gname = "3p", "Antigravity 3P"
        else:
            gid, gname = "gemini", "Antigravity Gemini"
        frac_clamped = clamp01(frac)
        rt = to_iso_time(qi.get("resetTime") or qi.get("reset_time"))
        prev = grouped.get(gid)
        if prev is None or frac_clamped < prev["frac"]:
            grouped[gid] = {"id": gid, "name": gname, "frac": frac_clamped, "resetTime": rt}

    groups = []
    for gid, info in grouped.items():
        b = {"bucketId": f"{gid}-5h", "window": "5h", "remainingFraction": info["frac"]}
        if info["resetTime"]:
            b["resetTime"] = info["resetTime"]
        groups.append({"id": gid, "provider": "antigravity", "displayName": info["name"], "updatedAt": ts, "buckets": [b]})
    return groups


def _probe_legacy_antigravity_desktop(debug: bool = False) -> bool:
    """Probes running Antigravity language_server processes exposing --csrf_token over loopback https/http."""
    try:
        out = subprocess.check_output(["/bin/ps", "-ax", "-o", "pid=,command="], text=True, stderr=subprocess.DEVNULL, timeout=3.0)
    except Exception as exc:
        if debug:
            sys.stderr.write(f"[antigravity] ps failed: {exc}\n")
        return False

    lsof_bin = "/usr/sbin/lsof" if os.path.exists("/usr/sbin/lsof") else (shutil.which("lsof") or "lsof")
    matched_ls = 0
    matched_csrf = 0
    for line in out.splitlines():
        low = line.lower()
        if "antigravity" not in low or ("language_server" not in low and "language-server" not in low):
            continue
        matched_ls += 1
        m_csrf = re.search(r"--(?:csrf_token|extension_server_csrf_token)(?:=|\s+)([^\s]+)", line)
        if not m_csrf:
            continue
        matched_csrf += 1
        csrf = m_csrf.group(1).strip("\"'")
        pid = line.strip().split(None, 1)[0]
        try:
            lsof_out = subprocess.check_output([lsof_bin, "-nP", "-iTCP", "-sTCP:LISTEN", "-a", "-p", pid], text=True, stderr=subprocess.DEVNULL, timeout=2.5)
        except Exception as exc:
            if debug:
                sys.stderr.write(f"[antigravity] lsof pid={pid} failed: {exc}\n")
            continue
        ports = sorted({int(m.group(1)) for m in re.finditer(r":(\d+)\s+\(LISTEN\)", lsof_out)})
        if debug:
            sys.stderr.write(f"[antigravity] probing pid={pid} ports={ports}\n")
        for port in ports:
            for scheme in ("https", "http"):
                resp = _post_loopback_json(scheme, port, QUOTA_SUMMARY_PATH, csrf, {"forceRefresh": True}, timeout=2.5)
                root = (resp.get("response") or resp.get("summary") or resp) if isinstance(resp, dict) else None
                raw_groups = root.get("groups") if isinstance(root, dict) else None
                ts = now_iso()
                groups = []
                if isinstance(raw_groups, list) and raw_groups:
                    for g in raw_groups:
                        if not isinstance(g, dict) or not isinstance(g.get("buckets"), list):
                            continue
                        name = str(g.get("displayName") or g.get("name") or "Gemini")
                        gl = name.lower()
                        gid = "gemini_flash" if "flash" in gl else ("3p" if ("claude" in gl or "gpt" in gl or "3p" in gl) else "gemini")
                        buckets = []
                        for b in g["buckets"]:
                            if not isinstance(b, dict) or b.get("disabled"):
                                continue
                            rem = b.get("remaining") if isinstance(b.get("remaining"), dict) else {}
                            frac = to_float(b.get("remainingFraction") if b.get("remainingFraction") is not None else rem.get("remainingFraction"))
                            if frac is None and rem.get("case") == "remainingFraction":
                                frac = to_float(rem.get("value"))
                            if frac is None:
                                continue
                            bid = str(b.get("bucketId") or b.get("id") or f"{gid}-5h")
                            win = "7d" if ("week" in f"{b.get('window', '')} {bid} {b.get('displayName', '')}".lower() or "7d" in bid.lower()) else "5h"
                            bo = {"bucketId": bid, "window": win, "remainingFraction": clamp01(frac)}
                            rt = to_iso_time(b.get("resetTime") or b.get("reset_time"))
                            if rt:
                                bo["resetTime"] = rt
                            buckets.append(bo)
                        if buckets:
                            groups.append({"id": gid, "provider": "antigravity", "displayName": name, "updatedAt": ts, "buckets": buckets})

                us = None
                if groups:
                    us = _post_loopback_json(scheme, port, USER_STATUS_PATH, csrf, METADATA_BODY, timeout=1.5)
                else:
                    us = _post_loopback_json(scheme, port, USER_STATUS_PATH, csrf, METADATA_BODY, timeout=2.0)
                    groups = _parse_user_status_groups(us, ts)

                if groups:
                    email = (us.get("userStatus") or {}).get("email") if isinstance(us, dict) else None
                    doc = {
                        "provider": "antigravity",
                        "source": "antigravity_desktop_legacy",
                        "displayName": "Antigravity",
                        "updatedAt": ts,
                        "accountEmail": email,
                        "planTier": "Antigravity",
                        "groups": groups,
                    }
                    write_json_atomic(os.path.join(PROVIDERS_DIR, "antigravity.json"), doc)
                    if debug:
                        sys.stderr.write(f"[antigravity] synced via local server {scheme}://127.0.0.1:{port}\n")
                    return True
    if debug:
        sys.stderr.write(f"[antigravity] desktop probe found {matched_ls} language_server(s), {matched_csrf} with csrf_token, 0 quota responses\n")
    return False


def _is_ide_launcher_cli(path: str) -> bool:
    """Avoid spawning Antigravity.app's Electron GUI launcher inside a background PTY."""
    try:
        real = os.path.realpath(path)
        if ".app/Contents/Resources/app/bin/" in real:
            return True
        with open(real, "rb") as f:
            head = f.read(1024)
        if head.startswith(b"#!") and (b"Electron" in head or b"VSCODE" in head or b"ELECTRON_RUN_AS_NODE" in head):
            return True
    except Exception:
        pass
    return False


def _find_agy_tui_cli() -> str:
    candidates = [
        "~/.local/bin/agy",
        "/opt/homebrew/bin/agy",
        "/usr/local/bin/agy",
        "~/.npm-global/bin/agy",
        "~/.volta/bin/agy",
        "~/.bun/bin/agy",
    ]
    for path in candidates:
        expanded = os.path.expanduser(path)
        if expanded and os.path.isfile(expanded) and os.access(expanded, os.X_OK) and not _is_ide_launcher_cli(expanded):
            return expanded
    found = shutil.which("agy")
    if found and not _is_ide_launcher_cli(found):
        return found
    return ""


def sync_antigravity(force: bool, debug: bool = False) -> tuple:
    """Returns (synced_bool, error_code_or_none)."""
    if _probe_legacy_antigravity_desktop(debug=debug):
        return True, None

    agy_bin = _find_agy_tui_cli()
    if not agy_bin:
        if debug:
            sys.stderr.write("[antigravity] standalone agy CLI not found (skipping GUI IDE launcher)\n")
        return False, "AGY_NOT_FOUND"

    sys_proxies = detect_macos_system_proxies()
    if debug:
        proxy_desc = sys_proxies.get("HTTPS_PROXY") or sys_proxies.get("ALL_PROXY") or "none"
        sys.stderr.write(f"[antigravity] spawning PTY cli={agy_bin} proxy={proxy_desc}\n")

    prov_file = os.path.join(PROVIDERS_DIR, "antigravity.json")
    prev_prov_mtime = os.path.getmtime(prov_file) if os.path.exists(prov_file) else 0.0
    prev_dest_mtime = os.path.getmtime(DEST_SNAPSHOT) if os.path.exists(DEST_SNAPSHOT) else 0.0

    pid, fd = pty.fork()
    if pid == 0:
        try:
            os.chdir(os.path.expanduser("~"))
        except Exception:
            pass
        os.environ["TERM"] = "xterm-256color"
        os.environ["PATH"] = os.path.expanduser("~/.local/bin") + ":/opt/homebrew/bin:/usr/local/bin:" + os.environ.get("PATH", "")
        for k, v in sys_proxies.items():
            os.environ.setdefault(k, v)
        os.execv(agy_bin, [agy_bin])
        os._exit(1)

    try:
        fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", 30, 120, 0, 0))
    except Exception:
        pass

    start = time.time()
    got_quota = False
    needs_login = False
    timeout_sec = 16.0 if force else 12.0
    tail_buf = bytearray()

    try:
        while time.time() - start < timeout_sec:
            r, _, _ = select.select([fd], [], [], 0.2)
            if r:
                try:
                    chunk = os.read(fd, 8192)
                    if not chunk:
                        break
                    tail_buf.extend(chunk)
                    if len(tail_buf) > 16384:
                        del tail_buf[:-8192]
                    if b"Select login method" in tail_buf or b"Google OAuth" in tail_buf:
                        needs_login = True
                        break
                except OSError:
                    break
            cur_prov_mtime = os.path.getmtime(prov_file) if os.path.exists(prov_file) else 0.0
            cur_dest_mtime = os.path.getmtime(DEST_SNAPSHOT) if os.path.exists(DEST_SNAPSHOT) else 0.0
            if cur_prov_mtime > prev_prov_mtime + 0.01 or cur_dest_mtime > prev_dest_mtime + 0.01:
                got_quota = True
                break
    finally:
        for fn in (
            lambda: os.close(fd),
            lambda: os.killpg(pid, signal.SIGKILL),
            lambda: os.waitpid(pid, os.WNOHANG),
        ):
            try:
                fn()
            except Exception:
                pass

    if got_quota:
        if debug:
            sys.stderr.write(f"[antigravity] PTY statusLine synced in {time.time() - start:.1f}s\n")
        return True, None
    if needs_login:
        if debug:
            sys.stderr.write("[antigravity] PTY detected login prompt -> AGY_LOGIN_REQUIRED\n")
        return False, "AGY_LOGIN_REQUIRED"
    if debug:
        clean_tail = re.sub(r"\x1b\[[0-9;?]*[A-Za-z]", "", tail_buf.decode("utf-8", "ignore"))
        clean_tail = " ".join(clean_tail.split())[-240:]
        sys.stderr.write(f"[antigravity] PTY timed out after {time.time() - start:.1f}s tail={clean_tail!r}\n")
    return False, "AGY_TIMEOUT"


def main() -> int:
    ap = argparse.ArgumentParser(description="GoldenMountainToken Multi-Agent Quota Sync Hub")
    ap.add_argument("--flavor", default=os.environ.get("GMT_EDITION_FLAVOR", "universal"),
                    help="universal | antigravity | claude | codex | grok | workbuddy")
    ap.add_argument("--force", action="store_true", help="Bypass 15s lock cooldown")
    ap.add_argument("--merge-only", action="store_true", help="Only merge existing providers/*.json without probing")
    ap.add_argument("--debug", action="store_true", help="Print diagnostic logs to stderr")
    args = ap.parse_args()

    flavor = (args.flavor or "universal").strip().lower()
    enabled = FLAVOR_PROVIDERS.get(flavor, FLAVOR_PROVIDERS["universal"])

    if args.merge_only:
        return 0 if merge_providers() else 2

    now = time.time()
    if not args.force and os.path.exists(LOCK_FILE) and (now - os.path.getmtime(LOCK_FILE) < 15.0):
        return 0

    try:
        os.makedirs(PROVIDERS_DIR, exist_ok=True)
        with open(LOCK_FILE, "w", encoding="utf-8") as lf:
            lf.write(str(os.getpid()))
    except Exception:
        pass

    synced_sources = []
    agy_err = None

    try:
        # 1. CodexBar multi-provider bridge (Codex, Claude, Grok, Antigravity, Cursor, Copilot)
        if "codexbar" in enabled:
            cb_synced = sync_via_codexbar(flavor=flavor, debug=args.debug)
            synced_sources.extend(cb_synced)

        # 2. usage-cli fallback (if CodexBar didn't already populate)
        if "usage_cli" in enabled and not synced_sources:
            u_synced = sync_via_usage_cli(flavor=flavor, debug=args.debug)
            synced_sources.extend(u_synced)

        # 3. Codex zero-dependency local rollout logs (if Codex not already fetched via CodexBar/usage-cli)
        if "codex" in enabled and "codex" not in synced_sources:
            if sync_codex_local_logs(debug=args.debug):
                synced_sources.append("codex")

        # 4. Antigravity connector (if enabled and not already fetched)
        if "antigravity" in enabled and "antigravity" not in synced_sources:
            ok, agy_err = sync_antigravity(force=args.force, debug=args.debug)
            if ok:
                synced_sources.append("antigravity")

        # 5. Merge all active providers (including passive statusLine providers like Claude Code / WorkBuddy!)
        merged = merge_providers()
        if synced_sources:
            print("SOURCES=" + ",".join(dict.fromkeys(synced_sources)))
            return 0
        if agy_err == "AGY_LOGIN_REQUIRED":
            sys.stderr.write("AGY_LOGIN_REQUIRED\n")
            return 3
        if merged:
            if args.debug:
                sys.stderr.write(f"[hub] no active sources refreshed (agy_err={agy_err}); keeping cached providers\n")
            print("SOURCES=cached_providers")
            return 0

        if agy_err == "AGY_NOT_FOUND":
            sys.stderr.write("AGY_NOT_FOUND\n")
            return 1
        return 2
    finally:
        try:
            if os.path.exists(LOCK_FILE):
                os.remove(LOCK_FILE)
        except Exception:
            pass


if __name__ == "__main__":
    sys.exit(main())
