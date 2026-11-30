#!/usr/bin/env bash
# Quick helper to push Antigravity quota snapshot into the live FSD dial
# Usage:
#   ./Scripts/sync-quota.sh <gemini_5h_pct> [gemini_7d_pct] [ai_credits] [3p_5h_pct]
#   Example: ./Scripts/sync-quota.sh 82 70 148 35
set -euo pipefail

SPRINT="${1:-84}"
WEEKLY="${2:-72}"
CREDITS="${3:-148}"
THIRD_PARTY="${4:-55}"

DEST="${HOME}/.config/agy-fsd-dial/quota_snapshot.json"
mkdir -p "$(dirname "$DEST")"

python3 - "$SPRINT" "$WEEKLY" "$CREDITS" "$THIRD_PARTY" "$DEST" <<'PY'
import json, os, sys
from datetime import datetime, timedelta, timezone

sprint = max(0.0, min(100.0, float(sys.argv[1]))) / 100.0
weekly = max(0.0, min(100.0, float(sys.argv[2]))) / 100.0
credits = max(0.0, float(sys.argv[3]))
tp = max(0.0, min(100.0, float(sys.argv[4]))) / 100.0
dest = sys.argv[5]

now = datetime.now(timezone.utc)
payload = {
    "timestamp": now.isoformat().replace("+00:00", "Z"),
    "plan_tier": "Google AI Ultra",
    "ai_credits": credits,
    "useG1Credits": True,
    "response": {
        "groups": [
            {
                "id": "gemini",
                "displayName": "Gemini Frontier",
                "buckets": [
                    {"bucketId": "gemini-5h", "window": "5h", "remainingFraction": sprint, "resetTime": (now + timedelta(hours=3, minutes=15)).isoformat().replace("+00:00", "Z")},
                    {"bucketId": "gemini-7d", "window": "7d", "remainingFraction": weekly, "resetTime": (now + timedelta(days=4, hours=10)).isoformat().replace("+00:00", "Z")}
                ]
            },
            {
                "id": "3p",
                "displayName": "Claude & GPT (3P)",
                "buckets": [
                    {"bucketId": "3p-5h", "window": "5h", "remainingFraction": tp, "resetTime": (now + timedelta(hours=2, minutes=10)).isoformat().replace("+00:00", "Z")},
                    {"bucketId": "3p-7d", "window": "7d", "remainingFraction": 0.78, "resetTime": (now + timedelta(days=3, hours=12)).isoformat().replace("+00:00", "Z")}
                ]
            }
        ]
    }
}

tmp = dest + ".tmp"
with open(tmp, "w", encoding="utf-8") as f:
    json.dump(payload, f, indent=2)
os.replace(tmp, dest)
print(f"Synced live snapshot -> {dest} (5h={int(sprint*100)}%, 7d={int(weekly*100)}%, credits={credits})")
PY
