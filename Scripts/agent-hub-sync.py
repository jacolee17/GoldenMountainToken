#!/usr/bin/env python3
"""
GoldenMountainToken Multi-Agent Quota Sync Hub (日照金山多 Agent 算力合流同步器).

Pulls live quota from installed agent tools on macOS and merges all active providers
into ~/.config/agy-fsd-dial/quota_snapshot.json so each desktop mountain can bind to
a different agent (Antigravity, Claude, Codex, Grok, WorkBuddy, Muse, 豆包工作, etc.).

Connectors (executed according to --flavor):
  1. CodexBar CLI (`codexbar usage --format json`)   -> Claude, Codex, Grok, Antigravity, Muse, Doubao, Cursor, Copilot
  2. usage-cli (`usage status --json`)               -> Claude, Codex, Antigravity, Grok, Muse
  3. Meta Muse Code CLI (`muse usage --json`)        -> 0-token native Muse 5h/7d subscription allowance
  4. Magpie CLI (`magpie quota --json`)              -> 豆包工作 (Doubao Work), Muse, and pooled providers
  5. ByteDance Doubao (`arkcli usage plan --format json` / opt-in Doubao Work Cookie quota summary)
  6. Codex local session rollout logs (~/.codex/sessions/**/rollout-*.jsonl) -> Zero-login Codex 5h/7d fallback
  7. Antigravity legacy local server (< 2.34 / IDE) + official `agy` CLI statusLine PTY fallback
  8. Passive statusLine providers already written to ~/.config/agy-fsd-dial/providers/*.json
     (Claude Code, WorkBuddy / CodeBuddy Code, Antigravity CLI, Muse, Doubao, or custom scripts)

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
    "universal": {"antigravity", "claude", "codex", "grok", "workbuddy", "muse", "doubao", "codexbar", "magpie", "usage_cli"},
    "all": {"antigravity", "claude", "codex", "grok", "workbuddy", "muse", "doubao", "codexbar", "magpie", "usage_cli"},
    "antigravity": {"antigravity"},
    "claude": {"claude", "codexbar", "magpie", "usage_cli"},
    "codex": {"codex", "codexbar", "magpie", "usage_cli"},
    "grok": {"grok", "codexbar", "magpie", "usage_cli"},
    "workbuddy": {"workbuddy"},
    "muse": {"muse", "codexbar", "magpie", "usage_cli"},
    "doubao": {"doubao", "codexbar", "magpie"},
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
        if not path:
            continue
        expanded = os.path.expanduser(path)
        if expanded and os.path.isfile(expanded) and os.access(expanded, os.X_OK):
            return expanded
    for name in names:
        found = shutil.which(name)
        if found:
            return found
    return ""


def _run_cmd_bounded(cmd: list, env: dict = None, timeout: float = 15.0, cwd: str = None, max_bytes: int = 262144):
    """Run a read-only CLI subprocess safely with closed stdin and SIGKILL cleanup on timeout."""
    proc = subprocess.Popen(
        cmd,
        stdin=subprocess.DEVNULL,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        env=env if env is not None else build_subprocess_env(),
        cwd=cwd or os.path.expanduser("~"),
        start_new_session=True,
    )
    try:
        out_b, err_b = proc.communicate(timeout=timeout)
    except subprocess.TimeoutExpired:
        try:
            os.killpg(proc.pid, signal.SIGKILL)
        except Exception:
            try:
                proc.kill()
            except Exception:
                pass
        try:
            proc.communicate(timeout=1.0)
        except Exception:
            pass
        return -1, "", "TIMEOUT"
    out_s = (out_b or b"")[:max_bytes].decode("utf-8", "ignore")
    err_s = (err_b or b"")[:65536].decode("utf-8", "ignore")
    return proc.returncode, out_s, err_s


def _normalize_provider_id(raw_prov: str) -> str:
    low = (raw_prov or "").strip().lower()
    if low in ("muse-code", "muse_code", "meta-muse", "meta_muse", "museai"):
        return "muse"
    if low in ("doubao-work", "doubao_work", "doubao-cli", "doubao_cli", "doubaowork", "volcengine-doubao", "ark-doubao"):
        return "doubao"
    return low


# ---------------------------------------------------------------------------
# Connector 1: CodexBar CLI (`codexbar usage --format json`)
# ---------------------------------------------------------------------------

def _window_label_from_minutes(window_minutes, default_label: str) -> str:
    mins = to_float(window_minutes)
    if mins is None:
        return default_label
    if mins >= 1440 * 20:
        return "30d"
    if mins >= 1440 * 3:
        return "7d"
    return "5h"


def _extract_codexbar_window_bucket(prov: str, entry, default_win: str):
    if not isinstance(entry, dict):
        return None
    used = to_float(entry.get("usedPercent") if entry.get("usedPercent") is not None else entry.get("used_percent"))
    rem = to_float(entry.get("remainingPercent") if entry.get("remainingPercent") is not None else entry.get("remaining_percent"))
    rem_frac = to_float(entry.get("remainingFraction") if entry.get("remainingFraction") is not None else entry.get("remaining_fraction"))
    if rem_frac is not None:
        frac = rem_frac
    elif rem is not None:
        frac = rem / 100.0
    elif used is not None:
        frac = 1.0 - (used / 100.0)
    else:
        return None
    win = _window_label_from_minutes(entry.get("windowMinutes") or entry.get("window_minutes"), default_win)
    b = {"bucketId": f"{prov}-{win}", "window": win, "remainingFraction": clamp01(frac)}
    rt = to_iso_time(
        entry.get("resetsAt")
        or entry.get("resets_at")
        or entry.get("resetsAtMs")
        or entry.get("resets_at_ms")
        or entry.get("resetTime")
        or entry.get("reset_time")
    )
    if rt:
        b["resetTime"] = rt
    return b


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
        "workbuddy": "WorkBuddy",
        "muse": "Muse Code",
        "doubao": "豆包工作",
        "cursor": "Cursor",
        "copilot": "GitHub Copilot",
        "gemini": "Gemini",
    }

    docs = []
    for item in entries:
        if not isinstance(item, dict):
            continue
        prov = _normalize_provider_id(str(item.get("provider") or item.get("id") or ""))
        if not prov:
            continue
        if allowed_providers and prov not in allowed_providers:
            continue
        usage = item.get("usage")
        if not isinstance(usage, dict):
            continue

        buckets = []
        seen_wins = set()
        for slot_key, default_win in (("primary", "5h"), ("secondary", "7d"), ("tertiary", "30d")):
            b = _extract_codexbar_window_bucket(prov, usage.get(slot_key), default_win)
            if b and b["window"] not in seen_wins:
                seen_wins.add(b["window"])
                buckets.append(b)

        # Fallback for Agent-Plan-only CodexBar payloads (e.g., Doubao Agent Plan extra windows)
        if not buckets:
            for extra_key in ("extraWindows", "extraRateWindows", "windows"):
                extras = usage.get(extra_key)
                if not isinstance(extras, list):
                    continue
                for entry in extras:
                    if not isinstance(entry, dict):
                        continue
                    eid = str(entry.get("id") or entry.get("key") or entry.get("label") or "").lower()
                    if "team" in eid:
                        continue
                    if any(tok in eid for tok in ("month", "30d", "1m")):
                        dw = "30d"
                    elif any(tok in eid for tok in ("week", "7d", "1w")):
                        dw = "7d"
                    else:
                        dw = "5h"
                    b = _extract_codexbar_window_bucket(prov, entry, dw)
                    if b and b["window"] not in seen_wins:
                        seen_wins.add(b["window"])
                        buckets.append(b)
                if buckets:
                    break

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
    if flavor in ("claude", "codex", "grok", "antigravity", "muse", "doubao"):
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
# Connector 3: Meta Muse Code CLI (`muse usage --json`, 0-token native)
# ---------------------------------------------------------------------------

def _capped_obs_iso(ms_or_sec_val) -> str:
    """Convert observed timestamp to ISO-8601 UTC capped at local wall clock."""
    raw = to_float(ms_or_sec_val)
    now_s = time.time()
    if raw is not None and raw > 0:
        obs_s = (raw / 1000.0) if raw > 1e11 else raw
        obs_s = min(obs_s, now_s)
        return datetime.fromtimestamp(obs_s, tz=timezone.utc).isoformat().replace("+00:00", "Z")
    return to_iso_time(ms_or_sec_val) or now_iso()


def _parse_muse_period(entry, bucket_id: str, default_win: str):
    if not isinstance(entry, dict):
        return None
    used = to_float(entry.get("usedPercent") if entry.get("usedPercent") is not None else entry.get("used_percent"))
    rem = to_float(entry.get("remainingPercent") if entry.get("remainingPercent") is not None else entry.get("remaining_percent"))
    rem_frac = to_float(entry.get("remainingFraction") if entry.get("remainingFraction") is not None else entry.get("remaining_fraction"))
    if rem_frac is not None:
        if not (0.0 <= rem_frac <= 1.0):
            return None
        frac = rem_frac
    elif rem is not None:
        if not (0.0 <= rem <= 100.0):
            return None
        frac = rem / 100.0
    elif used is not None:
        if not (0.0 <= used <= 100.0):
            return None
        frac = 1.0 - (used / 100.0)
    else:
        return None

    win = _window_label_from_minutes(
        entry.get("windowDurationMins") or entry.get("window_duration_mins"),
        default_win,
    )
    b = {
        "bucketId": bucket_id if win == default_win else f"muse-{win}",
        "window": win,
        "remainingFraction": clamp01(frac),
    }
    rt = to_iso_time(
        entry.get("resetsAtMs")
        or entry.get("resets_at_ms")
        or entry.get("resetsAt")
        or entry.get("resets_at")
    )
    if rt:
        b["resetTime"] = rt
    return b


def parse_muse_usage_json(parsed):
    """Parse Muse Code 1.4.13+ `muse usage --json` (schema v1).

    Invariant: `allowance: null` (e.g. server_sent_no_usage / api_key / no_allowance)
    returns None rather than fabricating 0% or 100%.
    """
    if not isinstance(parsed, dict):
        return None
    schema_v = parsed.get("schemaVersion")
    if schema_v is not None and schema_v != 1:
        return None
    allowance = parsed.get("allowance")
    if not isinstance(allowance, dict):
        return None

    buckets = []
    win_entry = (
        allowance.get("window")
        or allowance.get("five_hour")
        or allowance.get("fiveHour")
        or allowance.get("session")
        or allowance.get("primary")
    )
    b5 = _parse_muse_period(win_entry, "muse-5h", "5h")
    if b5:
        buckets.append(b5)

    wk_entry = (
        allowance.get("weekly")
        or allowance.get("seven_day")
        or allowance.get("sevenDay")
        or allowance.get("secondary")
    )
    b7 = _parse_muse_period(wk_entry, "muse-7d", "7d")
    if b7:
        buckets.append(b7)

    if not buckets:
        return None

    ts = _capped_obs_iso(allowance.get("asOfMs") or allowance.get("as_of_ms"))
    tier = str(allowance.get("tier") or parsed.get("tier") or "Muse Code").strip() or "Muse Code"
    return {
        "provider": "muse",
        "source": "muse_cli",
        "displayName": "Muse Code",
        "updatedAt": ts,
        "planTier": tier,
        "groups": [
            {
                "id": "muse",
                "provider": "muse",
                "displayName": "Muse Code",
                "updatedAt": ts,
                "buckets": buckets,
            }
        ],
    }


def parse_muse_usage_text(raw: str):
    """Defensive plain-text fallback if `muse usage` outputs human-readable percentages."""
    if not raw or not raw.strip():
        return None
    clean = re.sub(r"\x1b\[[0-9;?]*[A-Za-z]", "", raw)
    buckets = []
    seen = set()
    tier = "Muse Code"
    for line in clean.splitlines():
        s = line.strip()
        if not s:
            continue
        m_tier = re.search(r"(?:plan|tier)\s*[:\-]\s*(.+)$", s, re.I)
        if m_tier and len(m_tier.group(1).strip()) <= 64:
            tier = m_tier.group(1).strip()
        m_pct = re.search(r"(\d+(?:\.\d+)?)\s*%\s*(used|remaining|left)?", s, re.I)
        if not m_pct:
            continue
        pct_val = to_float(m_pct.group(1))
        if pct_val is None or not (0.0 <= pct_val <= 100.0):
            continue
        qual = (m_pct.group(2) or "").lower()
        low = s.lower()
        if any(tok in low for tok in ("weekly", "7-day", "7 day", "7d", "week")):
            win = "7d"
        elif any(tok in low for tok in ("5-hour", "5 hour", "5h", "session", "window", "current")):
            win = "5h"
        else:
            continue
        if win in seen:
            continue
        seen.add(win)
        is_rem = qual in ("remaining", "left") or ("remaining" in low) or ("left" in low)
        frac = (pct_val / 100.0) if is_rem else (1.0 - pct_val / 100.0)
        buckets.append({
            "bucketId": f"muse-{win}",
            "window": win,
            "remainingFraction": clamp01(frac),
        })

    if not buckets:
        return None
    ts = now_iso()
    return {
        "provider": "muse",
        "source": "muse_cli_text",
        "displayName": "Muse Code",
        "updatedAt": ts,
        "planTier": tier,
        "groups": [
            {
                "id": "muse",
                "provider": "muse",
                "displayName": "Muse Code",
                "updatedAt": ts,
                "buckets": buckets,
            }
        ],
    }


def sync_muse_cli(debug: bool = False) -> bool:
    """Poll Meta Muse Code subscription allowance via 0-token `muse usage --json`."""
    muse_bin = find_executable(
        ["muse"],
        extra_paths=(
            os.environ.get("MUSE_CLI_PATH", ""),
            "~/.local/bin/muse",
            "/opt/homebrew/bin/muse",
            "/usr/local/bin/muse",
        ),
    )
    if not muse_bin:
        return False

    env = build_subprocess_env()
    env["MUSE_NO_AUTO_UPDATE"] = "1"
    if debug:
        sys.stderr.write(f"[muse] running: {muse_bin} usage --json\n")
    rc, out, err = _run_cmd_bounded([muse_bin, "usage", "--json"], env=env, timeout=15.0)
    if rc != 0 or not out.strip():
        if debug:
            sys.stderr.write(f"[muse] usage --json exited rc={rc} err={err.strip()[:160]!r}\n")
        return False

    doc = None
    try:
        parsed = json.loads(out)
        doc = parse_muse_usage_json(parsed)
    except Exception:
        doc = parse_muse_usage_text(out)

    if not doc:
        if debug:
            sys.stderr.write("[muse] no active subscription allowance returned (keeping cached snapshot if any)\n")
        return False

    write_json_atomic(os.path.join(PROVIDERS_DIR, "muse.json"), doc)
    if debug:
        sys.stderr.write(f"[muse] synced {len(doc['groups'][0]['buckets'])} window(s)\n")
    return True


# ---------------------------------------------------------------------------
# Connector 4: Magpie CLI (`magpie quota --json`) -> Doubao Work, Muse, etc.
# ---------------------------------------------------------------------------

def _extract_magpie_buckets(prov: str, entry: dict) -> list:
    buckets = []
    seen = set()

    def _add(b):
        if b and b["window"] not in seen:
            seen.add(b["window"])
            buckets.append(b)

    # 1) Array of window cards (`windows` / `rateLimits` / `limits` / `quotas`)
    for list_key in ("windows", "rateLimits", "rate_limits", "limits", "quotas"):
        arr = entry.get(list_key)
        if not isinstance(arr, list):
            continue
        for w in arr:
            if not isinstance(w, dict):
                continue
            label = str(w.get("window") or w.get("name") or w.get("id") or w.get("label") or w.get("period") or "").lower()
            if any(tok in label for tok in ("month", "30d", "1m", "月")):
                dw = "30d"
            elif any(tok in label for tok in ("week", "7d", "1w", "周")):
                dw = "7d"
            else:
                dw = "5h"
            b = _extract_codexbar_window_bucket(prov, w, dw)
            if not b:
                rem_a = to_float(w.get("remaining") if w.get("remaining") is not None else w.get("remainingAmount"))
                tot_a = to_float(w.get("total") if w.get("total") is not None else w.get("limit"))
                used_a = to_float(w.get("used"))
                if tot_a and tot_a > 0:
                    if rem_a is not None:
                        frac = clamp01(rem_a / tot_a)
                    elif used_a is not None:
                        frac = clamp01(1.0 - used_a / tot_a)
                    else:
                        frac = None
                    if frac is not None:
                        b = {"bucketId": f"{prov}-{dw}", "window": dw, "remainingFraction": frac}
                        rt = to_iso_time(w.get("resetsAt") or w.get("resetAt") or w.get("resets_at") or w.get("expiresAt"))
                        if rt:
                            b["resetTime"] = rt
            _add(b)

    # 2) Dict slots (`fiveHour` / `primary`, `weekly` / `secondary`, `monthly` / `tertiary`)
    container = entry.get("quota") if isinstance(entry.get("quota"), dict) else entry
    for keys, dw in (
        (("primary", "fiveHour", "five_hour", "session", "window"), "5h"),
        (("secondary", "weekly", "sevenDay", "seven_day"), "7d"),
        (("tertiary", "monthly", "thirtyDay", "thirty_day"), "30d"),
    ):
        for k in keys:
            sub = container.get(k)
            if isinstance(sub, dict):
                _add(_extract_codexbar_window_bucket(prov, sub, dw))
                break

    # 3) Single-pool credits / balance (`remaining` + `total`, or `usedPercent` at root)
    if not buckets:
        _add(_extract_codexbar_window_bucket(prov, container, "30d"))
    if not buckets:
        rem_a = to_float(container.get("remaining") if container.get("remaining") is not None else container.get("remainingCredits"))
        tot_a = to_float(container.get("total") if container.get("total") is not None else container.get("totalCredits"))
        if rem_a is not None and tot_a is not None and tot_a > 0:
            b = {"bucketId": f"{prov}-30d", "window": "30d", "remainingFraction": clamp01(rem_a / tot_a)}
            rt = to_iso_time(container.get("resetsAt") or container.get("resetAt") or container.get("expiresAt"))
            if rt:
                b["resetTime"] = rt
            _add(b)

    return buckets


def parse_magpie_quota_entries(parsed, allowed_providers=None) -> list:
    """Normalize `magpie quota --json` output into per-provider documents."""
    items = None
    if isinstance(parsed, list):
        items = parsed
    elif isinstance(parsed, dict):
        for k in ("providers", "accounts", "quotas", "items", "cards", "data"):
            if isinstance(parsed.get(k), list):
                items = parsed[k]
                break
        if items is None:
            # Map keyed by provider id
            if any(isinstance(v, dict) for v in parsed.values()):
                items = []
                for k, v in parsed.items():
                    if isinstance(v, dict):
                        c = dict(v)
                        c.setdefault("provider", k)
                        items.append(c)
    if not isinstance(items, list):
        return []

    pretty_names = {
        "claude": "Claude",
        "codex": "Codex",
        "grok": "Grok",
        "antigravity": "Antigravity",
        "workbuddy": "WorkBuddy",
        "muse": "Muse Code",
        "doubao": "豆包工作",
    }

    docs = []
    seen_provs = set()
    for item in items:
        if not isinstance(item, dict):
            continue
        raw_p = str(item.get("provider") or item.get("providerId") or item.get("plugin") or item.get("id") or "").strip()
        prov = _normalize_provider_id(raw_p)
        if not prov or prov in seen_provs:
            continue
        if allowed_providers and prov not in allowed_providers:
            continue
        buckets = _extract_magpie_buckets(prov, item)
        if not buckets:
            continue
        seen_provs.add(prov)
        ts = to_iso_time(item.get("readAt") or item.get("updatedAt") or item.get("timestamp")) or now_iso()
        display = pretty_names.get(prov, prov.capitalize())
        plan = str(item.get("plan") or item.get("tier") or item.get("account") or display)
        gid = "gemini" if prov == "antigravity" else prov
        doc = {
            "provider": prov,
            "source": "magpie",
            "displayName": display,
            "updatedAt": ts,
            "accountEmail": item.get("email") or item.get("accountEmail"),
            "planTier": plan,
            "groups": [
                {
                    "id": gid,
                    "provider": prov,
                    "displayName": display,
                    "updatedAt": ts,
                    "buckets": buckets,
                }
            ],
        }
        credits = to_float(item.get("credits") if item.get("credits") is not None else item.get("remainingCredits"))
        if credits is not None:
            doc["aiCredits"] = credits
        docs.append(doc)
    return docs


def sync_via_magpie(flavor: str, already_synced: set, debug: bool = False) -> list:
    magpie_bin = find_executable(
        ["magpie"],
        extra_paths=("~/.local/bin/magpie", "/opt/homebrew/bin/magpie", "/usr/local/bin/magpie"),
    )
    if not magpie_bin:
        return []

    if debug:
        sys.stderr.write(f"[magpie] running: {magpie_bin} quota --json\n")
    rc, out, err = _run_cmd_bounded([magpie_bin, "quota", "--json"], timeout=15.0)
    if rc != 0 or not out.strip():
        if debug:
            sys.stderr.write(f"[magpie] quota --json failed rc={rc} err={err.strip()[:160]!r}\n")
        return []

    try:
        parsed = json.loads(out)
    except Exception as exc:
        if debug:
            sys.stderr.write(f"[magpie] invalid JSON: {exc}\n")
        return []

    allowed = None if flavor in ("universal", "all") else {flavor}
    docs = parse_magpie_quota_entries(parsed, allowed_providers=allowed)
    synced = []
    for doc in docs:
        prov = doc["provider"]
        if prov in already_synced:
            continue
        write_json_atomic(os.path.join(PROVIDERS_DIR, f"{prov}.json"), doc)
        synced.append(prov)
    return synced


# ---------------------------------------------------------------------------
# Connector 5: ByteDance 豆包工作 / Volcengine Ark (`arkcli` & opt-in Cookie)
# ---------------------------------------------------------------------------

def parse_arkcli_usage_payload(parsed):
    """Parse `arkcli usage plan --format json` (Coding Plan + Agent Plan windows)."""
    if not isinstance(parsed, dict):
        return None
    viewer = parsed.get("viewer")
    if isinstance(viewer, dict) and str(viewer.get("auth_method") or "").lower() == "none":
        return None

    items = parsed.get("items") or parsed.get("plans") or parsed.get("windows")
    if not isinstance(items, list) or not items:
        return None

    # Prefer personal Coding Plan / Agent Plan windows over team pools
    coding_buckets = []
    agent_buckets = []
    fallback_buckets = []

    def _classify_and_append(target: list, entry: dict, default_win: str):
        b = _extract_codexbar_window_bucket("doubao", entry, default_win)
        if not b:
            rem_a = to_float(entry.get("remaining") if entry.get("remaining") is not None else entry.get("remaining_amount"))
            tot_a = to_float(entry.get("total") if entry.get("total") is not None else entry.get("limit") if entry.get("limit") is not None else entry.get("quota"))
            used_a = to_float(entry.get("used") if entry.get("used") is not None else entry.get("used_amount"))
            if tot_a and tot_a > 0:
                if rem_a is not None:
                    frac = clamp01(rem_a / tot_a)
                elif used_a is not None:
                    frac = clamp01(1.0 - used_a / tot_a)
                else:
                    frac = None
                if frac is not None:
                    b = {"bucketId": f"doubao-{default_win}", "window": default_win, "remainingFraction": frac}
                    rt = to_iso_time(entry.get("resets_at") or entry.get("resetsAt") or entry.get("reset_time") or entry.get("resetTime"))
                    if rt:
                        b["resetTime"] = rt
        if b and not any(x["window"] == b["window"] for x in target):
            target.append(b)

    plan_tier = "豆包工作 · Ark"
    for item in items:
        if not isinstance(item, dict):
            continue
        scope = str(item.get("scope") or item.get("owner_type") or item.get("type") or "").lower()
        name = str(item.get("plan_name") or item.get("plan") or item.get("name") or item.get("id") or "").lower()
        is_team = ("team" in scope) or ("team" in name)
        if is_team:
            target = fallback_buckets
        elif "agent" in name or "agent" in scope:
            target = agent_buckets
            if item.get("plan_name") or item.get("name"):
                plan_tier = str(item.get("plan_name") or item.get("name"))
        else:
            target = coding_buckets
            if item.get("plan_name") or item.get("name"):
                plan_tier = str(item.get("plan_name") or item.get("name"))

        sub_windows = item.get("windows") or item.get("rate_windows") or item.get("quotas")
        if isinstance(sub_windows, list) and sub_windows:
            for w in sub_windows:
                if not isinstance(w, dict):
                    continue
                wname = str(w.get("window") or w.get("period") or w.get("name") or w.get("id") or "").lower()
                dw = "30d" if any(t in wname for t in ("month", "30d", "1m")) else ("7d" if any(t in wname for t in ("week", "7d", "1w")) else "5h")
                _classify_and_append(target, w, dw)
        else:
            wname = str(item.get("window") or item.get("period") or item.get("interval") or name).lower()
            dw = "30d" if any(t in wname for t in ("month", "30d", "1m")) else ("7d" if any(t in wname for t in ("week", "7d", "1w")) else "5h")
            _classify_and_append(target, item, dw)

    chosen = coding_buckets or agent_buckets or fallback_buckets
    if not chosen:
        return None

    ts = now_iso()
    return {
        "provider": "doubao",
        "source": "arkcli",
        "displayName": "豆包工作",
        "updatedAt": ts,
        "planTier": plan_tier,
        "groups": [
            {
                "id": "doubao",
                "provider": "doubao",
                "displayName": "豆包工作",
                "updatedAt": ts,
                "buckets": chosen,
            }
        ],
    }


def _sync_doubao_via_arkcli(debug: bool = False) -> bool:
    ark_bin = find_executable(
        ["arkcli"],
        extra_paths=(
            os.environ.get("ARKCLI_PATH", ""),
            "~/.local/bin/arkcli",
            "/opt/homebrew/bin/arkcli",
            "/usr/local/bin/arkcli",
        ),
    )
    if not ark_bin:
        return False

    env = build_subprocess_env()
    env["ARKCLI_NO_UPDATE_NOTIFIER"] = "1"
    if debug:
        sys.stderr.write(f"[doubao/arkcli] running: {ark_bin} usage plan --format json\n")
    rc, out, err = _run_cmd_bounded([ark_bin, "usage", "plan", "--format", "json"], env=env, timeout=15.0)
    if rc != 0 or not out.strip():
        if debug:
            sys.stderr.write(f"[doubao/arkcli] exited rc={rc} err={err.strip()[:160]!r}\n")
        return False

    try:
        parsed = json.loads(out)
    except Exception:
        return False

    doc = parse_arkcli_usage_payload(parsed)
    if not doc:
        return False

    write_json_atomic(os.path.join(PROVIDERS_DIR, "doubao.json"), doc)
    if debug:
        sys.stderr.write(f"[doubao/arkcli] synced {len(doc['groups'][0]['buckets'])} window(s)\n")
    return True


def _load_optin_doubao_cookie() -> str:
    """Read strictly user-supplied opt-in Doubao Work Cookie (never decrypts browser DBs)."""
    raw = (os.environ.get("DOUBAO_WORK_COOKIE") or "").strip()
    if not raw:
        cookie_path = os.path.join(CFG_DIR, "doubao_cookie.txt")
        if os.path.isfile(cookie_path):
            try:
                with open(cookie_path, "r", encoding="utf-8") as f:
                    raw = f.read().strip()
            except Exception:
                return ""
    if not raw:
        return ""
    raw = " ".join(raw.splitlines()).strip()
    if raw.lower().startswith("cookie:"):
        raw = raw[7:].strip()
    return raw


def parse_doubao_commerce_quota(parsed):
    """Parse read-only response from Doubao Work `/alice/commerce/sale/subscription/quota/summary/`."""
    if not isinstance(parsed, dict):
        return None
    code = parsed.get("code")
    if code is not None and code not in (0, "0", 200, "200"):
        return None

    root = parsed.get("data") if isinstance(parsed.get("data"), dict) else parsed
    if not isinstance(root, dict):
        return None

    buckets = []
    seen = set()

    def _add_window(wlabel: str, frac: float, rt=None):
        if wlabel in seen:
            return
        seen.add(wlabel)
        b = {"bucketId": f"doubao-{wlabel}", "window": wlabel, "remainingFraction": clamp01(frac)}
        if rt:
            b["resetTime"] = rt
        buckets.append(b)

    # 1) Inspect window / package / entitlement arrays if present
    rem_sum = 0.0
    tot_sum = 0.0
    for arr_key in ("windows", "quota_windows", "package_quotas", "entitlements", "quotas", "items"):
        arr = root.get(arr_key)
        if not isinstance(arr, list):
            continue
        for entry in arr:
            if not isinstance(entry, dict):
                continue
            wname = str(entry.get("window") or entry.get("window_type") or entry.get("period") or entry.get("name") or entry.get("type") or "").lower()
            wlabel = "30d" if any(t in wname for t in ("month", "30d", "1m", "月")) else ("7d" if any(t in wname for t in ("week", "7d", "1w", "周")) else "5h")
            b = _extract_codexbar_window_bucket("doubao", entry, wlabel)
            if b:
                _add_window(b["window"], b["remainingFraction"], b.get("resetTime"))
                continue
            e_rem = to_float(
                entry.get("remaining") if entry.get("remaining") is not None
                else entry.get("remaining_amount") if entry.get("remaining_amount") is not None
                else entry.get("quota_remaining_amount")
            )
            e_tot = to_float(
                entry.get("total") if entry.get("total") is not None
                else entry.get("total_amount") if entry.get("total_amount") is not None
                else entry.get("total_quota")
            )
            e_used = to_float(
                entry.get("used") if entry.get("used") is not None
                else entry.get("used_amount") if entry.get("used_amount") is not None
                else entry.get("used_quota")
            )
            if e_tot and e_tot > 0:
                if e_rem is not None:
                    rem_sum += max(0.0, e_rem)
                    tot_sum += e_tot
                    frac = clamp01(e_rem / e_tot)
                elif e_used is not None:
                    rem_sum += max(0.0, e_tot - e_used)
                    tot_sum += e_tot
                    frac = clamp01(1.0 - e_used / e_tot)
                else:
                    frac = None
                if frac is not None:
                    rt = to_iso_time(
                        entry.get("reset_at")
                        or entry.get("resetAt")
                        or entry.get("expire_at")
                        or entry.get("expireAt")
                    )
                    _add_window(wlabel, frac, rt)

    # 2) Top-level quota summary (`quota_remaining_amount` / `quota_total_amount` / `quota_used_amount`)
    credits = to_float(
        root.get("quota_remaining_amount")
        if root.get("quota_remaining_amount") is not None
        else root.get("remaining_amount")
    )
    total_amt = to_float(
        root.get("quota_total_amount")
        if root.get("quota_total_amount") is not None
        else root.get("total_amount")
        if root.get("total_amount") is not None
        else root.get("total_quota")
    )
    used_amt = to_float(
        root.get("quota_used_amount")
        if root.get("quota_used_amount") is not None
        else root.get("used_amount")
        if root.get("used_amount") is not None
        else root.get("used_quota")
    )
    if credits is None and tot_sum > 0:
        credits = rem_sum
    if not buckets:
        eff_tot = total_amt if (total_amt and total_amt > 0) else (tot_sum if tot_sum > 0 else None)
        if eff_tot:
            if credits is not None:
                frac = clamp01(credits / eff_tot)
            elif used_amt is not None:
                frac = clamp01(1.0 - used_amt / eff_tot)
            else:
                frac = None
            if frac is not None:
                rt = to_iso_time(root.get("reset_at") or root.get("expire_at") or root.get("next_reset_time"))
                _add_window("30d", frac, rt)

    if not buckets:
        return None

    sub = root.get("current_subscription") if isinstance(root.get("current_subscription"), dict) else {}
    plan = (
        sub.get("display")
        or sub.get("plan_name")
        or sub.get("name")
        or root.get("plan_name")
        or "豆包工作"
    )
    ts = now_iso()
    doc = {
        "provider": "doubao",
        "source": "doubao_work_cookie",
        "displayName": "豆包工作",
        "updatedAt": ts,
        "planTier": str(plan),
        "groups": [
            {
                "id": "doubao",
                "provider": "doubao",
                "displayName": "豆包工作",
                "updatedAt": ts,
                "buckets": buckets,
            }
        ],
    }
    if credits is not None:
        doc["aiCredits"] = credits
    return doc


def _sync_doubao_via_optin_cookie(debug: bool = False) -> bool:
    cookie = _load_optin_doubao_cookie()
    if not cookie:
        return False

    url = "https://www.doubao.com/alice/commerce/sale/subscription/quota/summary/"
    req = urllib.request.Request(
        url,
        data=b"{}",
        method="POST",
        headers={
            "Content-Type": "application/json",
            "Accept": "application/json",
            "Origin": "https://www.doubao.com",
            "Referer": "https://www.doubao.com/chat/",
            "User-Agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36",
            "Cookie": cookie,
        },
    )

    # Try direct first (CN domain), then system proxy if configured
    openers = [urllib.request.build_opener(urllib.request.ProxyHandler({}))]
    proxies = detect_macos_system_proxies()
    if proxies.get("HTTPS_PROXY"):
        openers.append(urllib.request.build_opener(urllib.request.ProxyHandler({"https": proxies["HTTPS_PROXY"], "http": proxies.get("HTTP_PROXY", proxies["HTTPS_PROXY"])})))

    parsed = None
    for opener in openers:
        try:
            with opener.open(req, timeout=6.0) as resp:
                if resp.status == 200:
                    raw = resp.read(262144)
                    parsed = json.loads(raw.decode("utf-8", "ignore"))
                    break
        except Exception as exc:
            if debug:
                sys.stderr.write(f"[doubao/cookie] request error: {type(exc).__name__}\n")
            continue

    if not isinstance(parsed, dict):
        return False

    doc = parse_doubao_commerce_quota(parsed)
    if not doc:
        if debug:
            sys.stderr.write("[doubao/cookie] response carried no readable quota summary\n")
        return False

    write_json_atomic(os.path.join(PROVIDERS_DIR, "doubao.json"), doc)
    if debug:
        sys.stderr.write(f"[doubao/cookie] synced {len(doc['groups'][0]['buckets'])} window(s)\n")
    return True


def sync_doubao(debug: bool = False) -> bool:
    """Sync 豆包工作 / Volcengine Doubao via arkcli or user opt-in Doubao Work Cookie."""
    if _sync_doubao_via_arkcli(debug=debug):
        return True
    if _sync_doubao_via_optin_cookie(debug=debug):
        return True
    return False


# ---------------------------------------------------------------------------
# Connector 6: Zero-dependency Codex CLI local rollout log reader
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
# Connector 7: Antigravity (Legacy Desktop < 2.34 / IDE + official agy CLI)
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
                    help="universal | antigravity | claude | codex | grok | workbuddy | muse | doubao")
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
        # 1. CodexBar multi-provider bridge (Codex, Claude, Grok, Antigravity, Muse, Doubao, Cursor, Copilot)
        if "codexbar" in enabled:
            cb_synced = sync_via_codexbar(flavor=flavor, debug=args.debug)
            synced_sources.extend(cb_synced)

        # 2. usage-cli fallback (if CodexBar didn't already populate)
        if "usage_cli" in enabled and not synced_sources:
            u_synced = sync_via_usage_cli(flavor=flavor, debug=args.debug)
            synced_sources.extend(u_synced)

        # 3. Meta Muse Code native 0-token CLI (`muse usage --json`)
        if "muse" in enabled and "muse" not in synced_sources:
            if sync_muse_cli(debug=args.debug):
                synced_sources.append("muse")

        # 4. Magpie CLI (`magpie quota --json`) -> Doubao Work, Muse & pooled providers
        if "magpie" in enabled:
            mp_synced = sync_via_magpie(flavor=flavor, already_synced=set(synced_sources), debug=args.debug)
            synced_sources.extend(mp_synced)

        # 5. ByteDance 豆包工作 / Volcengine Doubao (`arkcli` / opt-in Doubao Work Cookie)
        if "doubao" in enabled and "doubao" not in synced_sources:
            if sync_doubao(debug=args.debug):
                synced_sources.append("doubao")

        # 6. Codex zero-dependency local rollout logs (if Codex not already fetched via CodexBar/usage-cli)
        if "codex" in enabled and "codex" not in synced_sources:
            if sync_codex_local_logs(debug=args.debug):
                synced_sources.append("codex")

        # 7. Antigravity connector (if enabled and not already fetched)
        if "antigravity" in enabled and "antigravity" not in synced_sources:
            ok, agy_err = sync_antigravity(force=args.force, debug=args.debug)
            if ok:
                synced_sources.append("antigravity")

        # 8. Merge all active providers (including passive statusLine providers like Claude Code / WorkBuddy / Muse / Doubao!)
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
