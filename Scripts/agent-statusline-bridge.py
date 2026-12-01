#!/usr/bin/env python3
"""
Universal statusLine stdin bridge for GoldenMountainToken (日照金山).

Supports official statusLine hooks from:
  - Antigravity CLI (agy)          -> ~/.gemini/antigravity-cli/settings.json
  - Claude Code (claude)           -> ~/.claude/settings.json
  - WorkBuddy / CodeBuddy Code     -> ~/.codebuddy/settings.json
  - Custom JSON-emitting agents

Writes normalized provider state to ~/.config/agy-fsd-dial/providers/<provider>.json
and atomically merges all active providers into ~/.config/agy-fsd-dial/quota_snapshot.json.
Never clobbers healthy provider snapshots with empty init frames!
"""
import argparse
import json
import os
import sys
from datetime import datetime, timezone

CFG_DIR = os.path.expanduser("~/.config/agy-fsd-dial")
PROVIDERS_DIR = os.path.join(CFG_DIR, "providers")
DEST_SNAPSHOT = os.path.join(CFG_DIR, "quota_snapshot.json")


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
        s = val.strip()
        try:
            ts = float(s)
            if ts > 0:
                if ts > 1e11:
                    ts /= 1000.0
                return datetime.fromtimestamp(ts, tz=timezone.utc).isoformat().replace("+00:00", "Z")
        except ValueError:
            return s
    return None


def write_json_atomic(path: str, payload: dict) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = f"{path}.tmp.{os.getpid()}"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(payload, f, ensure_ascii=False)
    os.replace(tmp, path)


def merge_all_providers(dest: str = DEST_SNAPSHOT, providers_dir: str = PROVIDERS_DIR) -> bool:
    """Atomically merge all ~/.config/agy-fsd-dial/providers/*.json into quota_snapshot.json."""
    if not os.path.isdir(providers_dir):
        return False

    # Stable priority order for mountain pools in the HUD
    provider_order = {
        "antigravity": 10,
        "claude": 20,
        "codex": 30,
        "grok": 40,
        "workbuddy": 50,
    }

    provider_docs = []
    for fname in sorted(os.listdir(providers_dir)):
        if not fname.endswith(".json") or fname.startswith("."):
            continue
        fpath = os.path.join(providers_dir, fname)
        try:
            with open(fpath, "r", encoding="utf-8") as f:
                doc = json.load(f)
            if isinstance(doc, dict) and isinstance(doc.get("groups"), list) and doc["groups"]:
                provider_docs.append(doc)
        except Exception:
            continue

    if not provider_docs:
        return False

    provider_docs.sort(
        key=lambda d: (
            provider_order.get(str(d.get("provider", "")).lower().split(":")[0], 99),
            str(d.get("provider", "")),
        )
    )

    merged_groups = []
    seen_ids = set()
    latest_ts = ""
    primary_email = None
    primary_plan = None
    primary_credits = None
    connected_providers = []

    for doc in provider_docs:
        prov = str(doc.get("provider") or "custom").strip()
        if prov and prov not in connected_providers:
            connected_providers.append(prov)
        doc_ts = str(doc.get("updatedAt") or doc.get("timestamp") or "")
        if doc_ts > latest_ts:
            latest_ts = doc_ts
        if not primary_email and doc.get("accountEmail"):
            primary_email = doc["accountEmail"]
        if not primary_plan and doc.get("planTier"):
            primary_plan = doc["planTier"]
        if primary_credits is None and doc.get("aiCredits") is not None:
            primary_credits = doc["aiCredits"]

        for g in doc["groups"]:
            if not isinstance(g, dict):
                continue
            gid = str(g.get("id") or "").strip()
            if not gid:
                continue
            if gid in seen_ids:
                # Prefer fresher update if two sources report the same pool (e.g. CodexBar + statusLine)
                prev_idx = next((i for i, x in enumerate(merged_groups) if x.get("id") == gid), None)
                if prev_idx is not None:
                    prev_ts = str(merged_groups[prev_idx].get("updatedAt") or "")
                    cur_ts = str(g.get("updatedAt") or doc_ts)
                    if cur_ts >= prev_ts:
                        g_copy = dict(g)
                        g_copy.setdefault("provider", prov)
                        g_copy.setdefault("updatedAt", cur_ts or now_iso())
                        merged_groups[prev_idx] = g_copy
                continue
            seen_ids.add(gid)
            g_copy = dict(g)
            g_copy.setdefault("provider", prov)
            g_copy.setdefault("updatedAt", doc_ts or now_iso())
            merged_groups.append(g_copy)

    if not merged_groups:
        return False

    snapshot = {
        "timestamp": latest_ts or now_iso(),
        "source": "multi_agent_hub",
        "providers": connected_providers,
        "plan_tier": primary_plan or "Multi-Agent Hub",
        "response": {"groups": merged_groups},
    }
    if primary_email:
        snapshot["email"] = primary_email
    if primary_credits is not None:
        snapshot["ai_credits"] = primary_credits

    write_json_atomic(dest, snapshot)
    return True


def detect_provider(data: dict, explicit: str) -> str:
    if explicit and explicit != "auto":
        return explicit.lower()
    if isinstance(data.get("quota"), dict):
        return "antigravity"
    if isinstance(data.get("rate_limits"), dict):
        model_info = data.get("model")
        model_id = str(model_info.get("id", "") if isinstance(model_info, dict) else model_info or "").lower()
        if "codebuddy" in model_id or "workbuddy" in model_id or "hunyuan" in model_id:
            return "workbuddy"
        return "claude"
    if "codebuddy" in json.dumps(data, ensure_ascii=False).lower():
        return "workbuddy"
    return "custom"


def parse_antigravity_payload(data: dict, ts: str):
    q = data.get("quota")
    if not isinstance(q, dict) or not q:
        return None

    grouped = {}
    credits = to_float(data.get("ai_credits") or data.get("aiCredits"))
    for bucket_id, entry in q.items():
        if not isinstance(entry, dict):
            continue
        low = bucket_id.lower()
        if "credit" in low:
            amt = to_float(entry.get("remaining_amount") or entry.get("remaining_fraction"))
            if amt is not None:
                credits = amt
            continue
        frac = to_float(entry.get("remaining_fraction"))
        if frac is None:
            frac = to_float(entry.get("remainingFraction"))
        if frac is None:
            continue

        if "flash" in low:
            gid, gname = "gemini_flash", "Gemini Flash"
        elif "3p" in low or "claude" in low or "gpt" in low:
            gid, gname = "3p", "Antigravity 3P"
        elif "gemini" in low or "pro" in low or "neon" in low or "argon" in low:
            gid, gname = "gemini", "Antigravity Gemini"
        else:
            gid = f"antigravity_{bucket_id.split('-')[0].lower()}"
            gname = f"Antigravity {bucket_id}"

        is_weekly = ("week" in low) or ("7d" in low)
        bucket = {
            "bucketId": bucket_id,
            "window": "7d" if is_weekly else "5h",
            "remainingFraction": clamp01(frac),
        }
        rt = to_iso_time(entry.get("reset_time") or entry.get("resetTime"))
        if rt:
            bucket["resetTime"] = rt
        rs = to_float(entry.get("reset_in_seconds") or entry.get("resetInSeconds"))
        if rs is not None:
            bucket["resetInSeconds"] = rs

        grp = grouped.setdefault(gid, {"id": gid, "provider": "antigravity", "displayName": gname, "updatedAt": ts, "buckets": []})
        grp["buckets"].append(bucket)

    if not grouped:
        return None
    return {
        "provider": "antigravity",
        "displayName": "Antigravity",
        "updatedAt": ts,
        "accountEmail": data.get("email") or data.get("account_email"),
        "planTier": data.get("plan_tier") or data.get("planTier") or "Antigravity",
        "aiCredits": credits,
        "groups": list(grouped.values()),
    }


def _bucket_from_rate_limit(entry: dict, bucket_id: str, window: str):
    if not isinstance(entry, dict):
        return None
    rem = to_float(entry.get("remaining_fraction"))
    if rem is None:
        rem = to_float(entry.get("remainingFraction"))
    if rem is None:
        rem_pct = to_float(entry.get("remaining_percentage") if entry.get("remaining_percentage") is not None else entry.get("remainingPercent"))
        if rem_pct is not None:
            rem = rem_pct / 100.0
    if rem is None:
        used_pct = to_float(entry.get("used_percentage") if entry.get("used_percentage") is not None else entry.get("usedPercent"))
        if used_pct is not None:
            rem = 1.0 - (used_pct / 100.0)
    if rem is None:
        return None

    bucket = {
        "bucketId": bucket_id,
        "window": window,
        "remainingFraction": clamp01(rem),
    }
    rt = to_iso_time(entry.get("resets_at") or entry.get("resetsAt") or entry.get("reset_time") or entry.get("resetTime"))
    if rt:
        bucket["resetTime"] = rt
    return bucket


def parse_rate_limits_payload(data: dict, provider: str, ts: str):
    rl = data.get("rate_limits") or data.get("rateLimits")
    buckets = []
    if isinstance(rl, dict):
        five = _bucket_from_rate_limit(rl.get("five_hour") or rl.get("session") or rl.get("primary"), f"{provider}-5h", "5h")
        seven = _bucket_from_rate_limit(rl.get("seven_day") or rl.get("weekly") or rl.get("secondary"), f"{provider}-7d", "7d")
        if five:
            buckets.append(five)
        if seven:
            buckets.append(seven)

    # WorkBuddy / CodeBuddy fallback: if plan only emits context_window remaining in statusLine
    if not buckets and provider == "workbuddy":
        cw = data.get("context_window")
        if isinstance(cw, dict):
            used_pct = to_float(cw.get("used_percentage"))
            rem_pct = to_float(cw.get("remaining_percentage"))
            rem = None
            if rem_pct is not None:
                rem = rem_pct / 100.0
            elif used_pct is not None:
                rem = 1.0 - (used_pct / 100.0)
            if rem is not None:
                buckets.append({
                    "bucketId": "workbuddy-ctx",
                    "window": "5h",
                    "remainingFraction": clamp01(rem),
                    "description": "Context Window Remaining",
                })

    if not buckets:
        return None

    labels = {
        "claude": ("Claude Code", "Claude"),
        "workbuddy": ("WorkBuddy", "WorkBuddy"),
        "codex": ("Codex", "Codex"),
        "grok": ("Grok", "Grok"),
    }
    display_name, plan_label = labels.get(provider, (provider.capitalize(), provider.capitalize()))
    return {
        "provider": provider,
        "displayName": display_name,
        "updatedAt": ts,
        "accountEmail": data.get("email") or data.get("account_email"),
        "planTier": data.get("plan_tier") or data.get("planTier") or plan_label,
        "groups": [
            {
                "id": provider,
                "provider": provider,
                "displayName": display_name,
                "updatedAt": ts,
                "buckets": buckets,
            }
        ],
    }


def parse_generic_groups_payload(data: dict, provider: str, ts: str):
    root = data.get("response") if isinstance(data.get("response"), dict) else data
    raw_groups = root.get("groups") if isinstance(root, dict) else None
    if not isinstance(raw_groups, list) or not raw_groups:
        return None
    out = []
    for g in raw_groups:
        if isinstance(g, dict) and isinstance(g.get("buckets"), list) and g["buckets"]:
            gc = dict(g)
            gc.setdefault("provider", provider)
            gc.setdefault("updatedAt", ts)
            out.append(gc)
    if not out:
        return None
    return {
        "provider": provider,
        "displayName": provider.capitalize(),
        "updatedAt": ts,
        "accountEmail": data.get("email") or data.get("account_email"),
        "planTier": data.get("plan_tier") or data.get("planTier") or provider.capitalize(),
        "groups": out,
    }


def format_statusline(doc: dict) -> str:
    parts = []
    for g in doc.get("groups", [])[:2]:
        for b in g.get("buckets", [])[:2]:
            frac = to_float(b.get("remainingFraction"))
            if frac is not None:
                win = b.get("window") or "5h"
                parts.append(f"{win} {int(round(clamp01(frac) * 100))}%")
    if parts:
        return "⛰ " + " · ".join(parts[:3])
    return "⛰ 日照金山已同步"


def main() -> int:
    ap = argparse.ArgumentParser(description="GoldenMountainToken universal statusLine bridge")
    ap.add_argument("--provider", default="auto", help="antigravity | claude | workbuddy | codex | custom | auto")
    args = ap.parse_args()

    raw_str = sys.stdin.read()
    if not raw_str.strip():
        return 0

    os.makedirs(PROVIDERS_DIR, exist_ok=True)
    # Persist latest raw payload per provider for quick troubleshooting
    raw_log = os.path.join(CFG_DIR, f"last_statusline_{args.provider}.json" if args.provider != "auto" else "last_statusline_raw.json")
    try:
        tmp_raw = f"{raw_log}.tmp.{os.getpid()}"
        with open(tmp_raw, "w", encoding="utf-8") as rf:
            rf.write(raw_str)
        os.replace(tmp_raw, raw_log)
    except Exception:
        pass

    try:
        data = json.loads(raw_str)
    except Exception:
        print("⛰")
        return 0

    if not isinstance(data, dict):
        print("⛰")
        return 0

    provider = detect_provider(data, args.provider)
    ts = to_iso_time(data.get("timestamp") or data.get("updated_at")) or now_iso()

    doc = None
    if provider == "antigravity":
        doc = parse_antigravity_payload(data, ts) or parse_generic_groups_payload(data, provider, ts)
    else:
        doc = parse_rate_limits_payload(data, provider, ts) or parse_antigravity_payload(data, ts) or parse_generic_groups_payload(data, provider, ts)

    if doc and doc.get("groups"):
        prov_file = os.path.join(PROVIDERS_DIR, f"{provider}.json")
        write_json_atomic(prov_file, doc)
        merge_all_providers()
        print(format_statusline(doc))
    else:
        print("⛰ 同步中...")
    return 0


if __name__ == "__main__":
    sys.exit(main())
