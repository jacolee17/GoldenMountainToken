#!/usr/bin/env python3
"""
Zero-token, dual-source live quota sync helper for GoldenMountainToken (日照金山).

Priority 1 (Primary, ~0.2s): Direct local probe of running Antigravity Desktop App / IDE
  language_server loopback endpoint (RetrieveUserQuotaSummary -> GetUserStatus -> GetCommandModelConfigs).
  Requires no separate agy CLI login!
Priority 2 (Fallback): Official Antigravity CLI (agy) statusLine PTY sync when desktop app is closed.
"""
import fcntl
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
import urllib.error
import urllib.request
from datetime import datetime, timezone

DEST = os.path.expanduser("~/.config/agy-fsd-dial/quota_snapshot.json")
LOCK = os.path.expanduser("~/.config/agy-fsd-dial/.sync.lock")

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
COMMAND_MODEL_CONFIG_PATH = "/exa.language_server_pb.LanguageServerService/GetCommandModelConfigs"


def _now_iso() -> str:
    return datetime.now(timezone.utc).isoformat().replace("+00:00", "Z")


def _to_float(val):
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


def _write_snapshot_atomic(payload: dict) -> None:
    os.makedirs(os.path.dirname(DEST), exist_ok=True)
    tmp = f"{DEST}.tmp.{os.getpid()}"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(payload, f, ensure_ascii=False)
    os.replace(tmp, DEST)


def _extract_flag(cmd: str, flag: str) -> str:
    m = re.search(rf"{re.escape(flag)}(?:=|\s+)([^\s]+)", cmd)
    return m.group(1).strip("\"'") if m else ""


def _detect_desktop_servers():
    """Return running Antigravity desktop app / IDE language_server processes sorted by priority."""
    try:
        out = subprocess.check_output(
            ["/bin/ps", "-ax", "-o", "pid=,command="],
            text=True,
            stderr=subprocess.DEVNULL,
            timeout=3.0,
        )
    except Exception:
        return []

    candidates = []
    for line in out.splitlines():
        line = line.strip()
        if not line:
            continue
        parts = line.split(None, 1)
        if len(parts) < 2:
            continue
        try:
            pid = int(parts[0])
        except ValueError:
            continue
        cmd = parts[1]
        lower = cmd.lower()
        if "language_server" not in lower and "language-server" not in lower:
            continue
        if "antigravity" not in lower:
            continue
        csrf = _extract_flag(cmd, "--csrf_token")
        if not csrf:
            continue
        ext_port_str = _extract_flag(cmd, "--extension_server_port")
        ext_port = int(ext_port_str) if ext_port_str.isdigit() else None
        ext_csrf = _extract_flag(cmd, "--extension_server_csrf_token") or csrf
        is_ide = ("antigravity-ide" in lower) or ("/extensions/antigravity/" in lower)
        # Priority 0: Antigravity 2.0 desktop app; Priority 1: Antigravity IDE extension
        priority = 1 if is_ide else 0
        candidates.append({
            "pid": pid,
            "csrf": csrf,
            "ext_port": ext_port,
            "ext_csrf": ext_csrf,
            "is_ide": is_ide,
            "priority": priority,
        })

    candidates.sort(key=lambda c: (c["priority"], -c["pid"]))
    return candidates


def _listening_ports(pid: int):
    lsof_bin = "/usr/sbin/lsof" if os.path.exists("/usr/sbin/lsof") else (shutil.which("lsof") or "lsof")
    try:
        out = subprocess.check_output(
            [lsof_bin, "-nP", "-iTCP", "-sTCP:LISTEN", "-a", "-p", str(pid)],
            text=True,
            stderr=subprocess.DEVNULL,
            timeout=3.0,
        )
    except Exception:
        return []

    ports = []
    seen = set()
    for line in out.splitlines():
        m = re.search(r":(\d+)\s+\(LISTEN\)", line)
        if m:
            p = int(m.group(1))
            if p not in seen:
                seen.add(p)
                ports.append(p)
    return ports


def _detect_macos_system_proxies() -> dict:
    """Read active macOS System Proxy via scutil --proxy so GUI apps and LaunchAgents can reach Google APIs."""
    env = {}
    scutil_bin = "/usr/sbin/scutil" if os.path.exists("/usr/sbin/scutil") else (shutil.which("scutil") or "")
    if not scutil_bin:
        return env
    try:
        out = subprocess.check_output(
            [scutil_bin, "--proxy"],
            text=True,
            stderr=subprocess.DEVNULL,
            timeout=2.0,
        )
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
        if "HTTPS_PROXY" not in env:
            env["HTTPS_PROXY"] = url
            env["https_proxy"] = url
        if "HTTP_PROXY" not in env:
            env["HTTP_PROXY"] = url
            env["http_proxy"] = url

    if env:
        env["NO_PROXY"] = "127.0.0.1,localhost"
        env["no_proxy"] = "127.0.0.1,localhost"
    return env


def _post_json(scheme: str, port: int, path: str, csrf: str, body: dict, timeout: float = 2.5):
    url = f"{scheme}://127.0.0.1:{port}{path}"
    data = json.dumps(body).encode("utf-8")
    req = urllib.request.Request(
        url,
        data=data,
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


def _normalize_group_id(raw_id: str, display_name: str):
    combined = f"{raw_id} {display_name}".lower()
    if "flash" in combined:
        return "gemini_flash", display_name or "Gemini Flash"
    if "3p" in combined or "claude" in combined or "gpt" in combined or "anthropic" in combined or "openai" in combined:
        return "3p", display_name or "Claude & GPT (3P)"
    if "gemini" in combined or "neon" in combined or "argon" in combined or "pro" in combined:
        return "gemini", display_name or "Gemini Models"
    clean_id = (raw_id or display_name or "group").strip().lower().replace(" ", "_")
    return clean_id, (display_name or raw_id or "Quota")


def _extract_bucket_fraction(bucket: dict):
    frac = _to_float(bucket.get("remainingFraction"))
    if frac is None:
        frac = _to_float(bucket.get("remaining_fraction"))
    if frac is None:
        rem = bucket.get("remaining")
        if isinstance(rem, dict):
            frac = _to_float(rem.get("remainingFraction"))
            if frac is None:
                frac = _to_float(rem.get("remaining_fraction"))
            if frac is None and rem.get("case") == "remainingFraction":
                frac = _to_float(rem.get("value"))
    return frac


def _extract_bucket_credits(bucket: dict):
    amt = _to_float(bucket.get("remainingAmount"))
    if amt is None:
        amt = _to_float(bucket.get("remaining_amount"))
    if amt is None:
        rem = bucket.get("remaining")
        if isinstance(rem, dict):
            amt = _to_float(rem.get("remainingAmount"))
            if amt is None:
                amt = _to_float(rem.get("remaining_amount"))
            if amt is None and rem.get("case") == "remainingAmount":
                amt = _to_float(rem.get("value"))
    return amt


def _infer_window(bucket: dict) -> str:
    w = str(bucket.get("window") or "").lower()
    bid = str(bucket.get("bucketId") or bucket.get("id") or "").lower()
    dname = str(bucket.get("displayName") or bucket.get("name") or "").lower()
    desc = str(bucket.get("description") or "").lower()
    combined = f"{w} {bid} {dname}"
    if "7d" in combined or "week" in combined:
        return "7d"
    if "5h" in combined or "session" in combined or "hour" in combined:
        return "5h"
    if "weekly" in desc:
        return "7d"
    return "5h"


def _extract_identity(user_status_resp: dict):
    email = None
    plan_tier = None
    credits = None
    if not isinstance(user_status_resp, dict):
        return email, plan_tier, credits
    us = user_status_resp.get("userStatus")
    if not isinstance(us, dict):
        return email, plan_tier, credits
    email = us.get("email") or None
    tier = us.get("userTier")
    if isinstance(tier, dict) and tier.get("name"):
        plan_tier = str(tier["name"]).strip()
    ps = us.get("planStatus")
    if isinstance(ps, dict):
        pi = ps.get("planInfo")
        if isinstance(pi, dict) and not plan_tier:
            for k in ("planDisplayName", "displayName", "productName", "planName", "planShortName"):
                if pi.get(k):
                    plan_tier = str(pi[k]).strip()
                    break
        for ck in ("availablePromptCredits", "availableFlowCredits", "availableAiCredits"):
            cv = _to_float(ps.get(ck))
            if cv is not None:
                credits = cv
                break
    return email, plan_tier, credits


def _parse_quota_summary(resp: dict):
    if not isinstance(resp, dict):
        return None, None
    root = resp.get("response") or resp.get("summary") or resp
    if not isinstance(root, dict):
        return None, None
    raw_groups = root.get("groups")
    if not isinstance(raw_groups, list) or not raw_groups:
        return None, None

    normalized_groups = []
    extracted_credits = None
    for g in raw_groups:
        if not isinstance(g, dict):
            continue
        raw_id = str(g.get("id") or "")
        raw_name = str(g.get("displayName") or g.get("name") or raw_id or "Quota").strip()
        raw_buckets = g.get("buckets")
        if not isinstance(raw_buckets, list):
            continue

        gid, gname = _normalize_group_id(raw_id, raw_name)
        buckets_out = []
        for b in raw_buckets:
            if not isinstance(b, dict):
                continue
            bid = str(b.get("bucketId") or b.get("id") or "").strip()
            bname = str(b.get("displayName") or b.get("name") or bid).strip()
            if "credit" in f"{bid} {bname}".lower():
                cv = _extract_bucket_credits(b)
                if cv is not None:
                    extracted_credits = cv
                continue
            if b.get("disabled"):
                continue
            frac = _extract_bucket_fraction(b)
            if frac is None:
                continue
            win = _infer_window(b)
            bucket_obj = {
                "bucketId": bid or f"{gid}-{win}",
                "displayName": bname or bid or f"{gname} {win}",
                "window": win,
                "remainingFraction": frac,
                "disabled": False,
            }
            if b.get("resetTime") is not None:
                bucket_obj["resetTime"] = b["resetTime"]
            elif b.get("reset_time") is not None:
                bucket_obj["resetTime"] = b["reset_time"]
            if b.get("resetInSeconds") is not None:
                bucket_obj["resetInSeconds"] = b["resetInSeconds"]
            elif b.get("reset_in_seconds") is not None:
                bucket_obj["resetInSeconds"] = b["reset_in_seconds"]
            if b.get("description"):
                bucket_obj["description"] = b["description"]
            buckets_out.append(bucket_obj)

        if buckets_out:
            normalized_groups.append({
                "id": gid,
                "displayName": gname,
                "buckets": buckets_out,
            })

    if not normalized_groups:
        return None, extracted_credits
    return normalized_groups, extracted_credits


def _parse_model_configs(configs: list):
    """Group legacy clientModelConfigs (GetUserStatus / GetCommandModelConfigs) into Gemini / 3P pools."""
    if not isinstance(configs, list):
        return None
    by_pool = {}
    for cfg in configs:
        if not isinstance(cfg, dict):
            continue
        qi = cfg.get("quotaInfo")
        if not isinstance(qi, dict):
            continue
        frac = _to_float(qi.get("remainingFraction"))
        if frac is None:
            continue
        label = str(cfg.get("label") or "")
        low = label.lower()
        if any(skip in low for skip in ("image", "autocomplete", "lite")):
            continue
        if "flash" in low:
            gid, gname = "gemini_flash", "Gemini Flash"
        elif "claude" in low or "gpt" in low or "sonnet" in low or "opus" in low:
            gid, gname = "3p", "Claude & GPT (3P)"
        elif "gemini" in low or "neon" in low or "argon" in low:
            gid, gname = "gemini", "Gemini Models"
        else:
            continue
        prev = by_pool.get(gid)
        if prev is None or frac < prev["remainingFraction"]:
            by_pool[gid] = {
                "id": gid,
                "displayName": gname,
                "remainingFraction": frac,
                "resetTime": qi.get("resetTime"),
            }
    if not by_pool:
        return None
    groups = []
    for gid in ("gemini", "3p", "gemini_flash"):
        if gid not in by_pool:
            continue
        item = by_pool[gid]
        bucket = {
            "bucketId": f"{gid}-5h",
            "window": "5h",
            "remainingFraction": item["remainingFraction"],
        }
        if item.get("resetTime"):
            bucket["resetTime"] = item["resetTime"]
        groups.append({
            "id": gid,
            "displayName": item["displayName"],
            "buckets": [bucket],
        })
    return groups or None


def probe_desktop_app(debug: bool = False) -> bool:
    servers = _detect_desktop_servers()
    if debug:
        sys.stderr.write(f"[desktop] detected {len(servers)} language_server candidate(s)\n")
    if not servers:
        return False

    for srv in servers:
        ports = _listening_ports(srv["pid"])
        endpoints = [("https", p, srv["csrf"]) for p in ports]
        if srv["ext_port"] is not None:
            endpoints.append(("http", srv["ext_port"], srv["ext_csrf"]))

        if debug:
            sys.stderr.write(f"[desktop] pid={srv['pid']} is_ide={srv['is_ide']} ports={ports} ext={srv['ext_port']}\n")

        for scheme, port, csrf in endpoints:
            # 1. Preferred: RetrieveUserQuotaSummary (includes 5h + 7d weekly pools)
            summary_resp = _post_json(scheme, port, QUOTA_SUMMARY_PATH, csrf, {"forceRefresh": True}, timeout=3.0)
            groups, summary_credits = _parse_quota_summary(summary_resp)
            if groups:
                us_resp = _post_json(scheme, port, USER_STATUS_PATH, csrf, METADATA_BODY, timeout=1.5)
                email, plan_tier, status_credits = _extract_identity(us_resp)
                payload = {
                    "timestamp": _now_iso(),
                    "source": "antigravity_desktop_app",
                    "plan_tier": plan_tier or "Antigravity",
                    "response": {"groups": groups},
                }
                if email:
                    payload["email"] = email
                credits = summary_credits if summary_credits is not None else status_credits
                if credits is not None:
                    payload["ai_credits"] = credits
                _write_snapshot_atomic(payload)
                if debug:
                    sys.stderr.write(f"[desktop] synced RetrieveUserQuotaSummary via {scheme}://127.0.0.1:{port}\n")
                return True

            # 2. Fallback: GetUserStatus (model-level 5h quotas + account identity)
            us_resp = _post_json(scheme, port, USER_STATUS_PATH, csrf, METADATA_BODY, timeout=2.5)
            if isinstance(us_resp, dict) and isinstance(us_resp.get("userStatus"), dict):
                us = us_resp["userStatus"]
                cascade = us.get("cascadeModelConfigData") or {}
                configs = cascade.get("clientModelConfigs") or []
                groups = _parse_model_configs(configs)
                if groups:
                    email, plan_tier, status_credits = _extract_identity(us_resp)
                    payload = {
                        "timestamp": _now_iso(),
                        "source": "antigravity_desktop_app_status",
                        "plan_tier": plan_tier or "Antigravity",
                        "response": {"groups": groups},
                    }
                    if email:
                        payload["email"] = email
                    if status_credits is not None:
                        payload["ai_credits"] = status_credits
                    _write_snapshot_atomic(payload)
                    if debug:
                        sys.stderr.write(f"[desktop] synced GetUserStatus via {scheme}://127.0.0.1:{port}\n")
                    return True

            # 3. Fallback: GetCommandModelConfigs
            cm_resp = _post_json(scheme, port, COMMAND_MODEL_CONFIG_PATH, csrf, METADATA_BODY, timeout=2.5)
            if isinstance(cm_resp, dict) and isinstance(cm_resp.get("clientModelConfigs"), list):
                groups = _parse_model_configs(cm_resp["clientModelConfigs"])
                if groups:
                    payload = {
                        "timestamp": _now_iso(),
                        "source": "antigravity_desktop_app_models",
                        "plan_tier": "Antigravity",
                        "response": {"groups": groups},
                    }
                    _write_snapshot_atomic(payload)
                    if debug:
                        sys.stderr.write(f"[desktop] synced GetCommandModelConfigs via {scheme}://127.0.0.1:{port}\n")
                    return True

    return False


def find_agy_bin() -> str:
    candidates = [
        os.path.expanduser("~/.local/bin/agy"),
        shutil.which("agy") or "",
        "/opt/homebrew/bin/agy",
        "/usr/local/bin/agy",
        "/Applications/Antigravity.app/Contents/Resources/app/bin/agy",
    ]
    for path in candidates:
        if path and os.path.isfile(path) and os.access(path, os.X_OK):
            return path
    return ""


def has_fresh_quota(prev_mtime: float) -> bool:
    if not os.path.exists(DEST):
        return False
    if os.path.getmtime(DEST) <= prev_mtime + 0.01:
        return False
    try:
        with open(DEST, "r", encoding="utf-8") as f:
            d = json.load(f)
        if isinstance(d.get("quota"), dict) and len(d["quota"]) > 0:
            return True
        resp = d.get("response")
        if isinstance(resp, dict) and isinstance(resp.get("groups"), list) and len(resp["groups"]) > 0:
            return True
        return False
    except Exception:
        return False


def probe_agy_cli(force: bool, debug: bool = False) -> int:
    agy_bin = find_agy_bin()
    if not agy_bin or not os.path.exists(agy_bin):
        sys.stderr.write("AGY_NOT_FOUND\n")
        return 1

    sys_proxies = _detect_macos_system_proxies()
    if debug and sys_proxies:
        sys.stderr.write(f"[cli] inherited macOS system proxy: {sys_proxies.get('HTTPS_PROXY') or sys_proxies.get('ALL_PROXY')}\n")

    prev_mtime = os.path.getmtime(DEST) if os.path.exists(DEST) else 0.0
    pid, fd = pty.fork()
    if pid == 0:
        try:
            os.chdir(os.path.expanduser("~"))
        except Exception:
            pass
        os.environ["TERM"] = "xterm-256color"
        os.environ["PATH"] = (
            os.path.expanduser("~/.local/bin")
            + ":/opt/homebrew/bin:/usr/local/bin:"
            + os.environ.get("PATH", "")
        )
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
    timeout_sec = 10.5 if force else 8.5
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
            if has_fresh_quota(prev_mtime):
                got_quota = True
                break
    finally:
        try:
            os.close(fd)
        except Exception:
            pass
        try:
            os.killpg(pid, signal.SIGKILL)
        except Exception:
            try:
                os.kill(pid, signal.SIGKILL)
            except Exception:
                pass
        try:
            os.waitpid(pid, os.WNOHANG)
        except Exception:
            pass

    if got_quota:
        print("SOURCE=agy_cli")
        return 0
    if needs_login:
        sys.stderr.write("AGY_LOGIN_REQUIRED\n")
        return 3
    if debug:
        sys.stderr.write("[cli] timed out waiting for statusLine quota\n")
    return 2


def main() -> int:
    force = "--force" in sys.argv[1:]
    debug = "--debug" in sys.argv[1:]
    cli_only = "--cli-only" in sys.argv[1:]

    now = time.time()
    if not force and os.path.exists(LOCK) and (now - os.path.getmtime(LOCK) < 15.0):
        return 0
    try:
        os.makedirs(os.path.dirname(LOCK), exist_ok=True)
        with open(LOCK, "w", encoding="utf-8") as lf:
            lf.write(str(os.getpid()))
    except Exception:
        pass

    try:
        if not cli_only and probe_desktop_app(debug=debug):
            print("SOURCE=desktop_app")
            return 0
        return probe_agy_cli(force=force, debug=debug)
    finally:
        try:
            if os.path.exists(LOCK):
                os.remove(LOCK)
        except Exception:
            pass


if __name__ == "__main__":
    sys.exit(main())
