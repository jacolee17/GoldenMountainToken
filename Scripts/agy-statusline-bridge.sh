#!/usr/bin/env bash
# Official Antigravity CLI (agy) statusLine bridge -> AntigravityFSD.app (日照金山)
# Only updates quota_snapshot.json when incoming payload contains real quota data (never clobbers with empty init frames!)
set -euo pipefail

CFG_DIR="${HOME}/.config/agy-fsd-dial"
DEST="${CFG_DIR}/quota_snapshot.json"
RAW_LOG="${CFG_DIR}/last_statusline_raw.json"
mkdir -p "$CFG_DIR"

PAYLOAD="$(cat)"
[ -z "$PAYLOAD" ] && exit 0

python3 - "$PAYLOAD" "$DEST" "$RAW_LOG" <<'PY'
import json, os, sys
from datetime import datetime, timezone

raw_str, dest, raw_log = sys.argv[1], sys.argv[2], sys.argv[3]

try:
    with open(raw_log + ".tmp", "w", encoding="utf-8") as rf:
        rf.write(raw_str)
    os.replace(raw_log + ".tmp", raw_log)
except Exception:
    pass

try:
    data = json.loads(raw_str)
except Exception:
    print("⛰")
    sys.exit(0)

if not isinstance(data, dict):
    print("⛰")
    sys.exit(0)

q = data.get("quota")
has_real_quota = (isinstance(q, dict) and len(q) > 0) or ("response" in data) or ("userStatus" in data)

if has_real_quota:
    if "timestamp" not in data and "updated_at" not in data:
        data["timestamp"] = datetime.now(timezone.utc).isoformat().replace("+00:00", "Z")
    tmp = dest + f".tmp.{os.getpid()}"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False)
    os.replace(tmp, dest)

    parts = []
    if isinstance(q, dict):
        for k, v in q.items():
            if isinstance(v, dict) and "remaining_fraction" in v:
                parts.append(f"{k} {int(round(float(v['remaining_fraction']) * 100))}%")
            elif isinstance(v, dict) and "remaining_amount" in v:
                parts.append(f"CR {int(round(float(v['remaining_amount'])))}")
    print("⛰ " + (" · ".join(parts[:3]) if parts else "日照金山已同步"))
else:
    print("⛰ 同步中...")
PY
