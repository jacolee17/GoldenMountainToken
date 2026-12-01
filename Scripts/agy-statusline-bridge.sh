#!/usr/bin/env bash
# Backward-compatible Antigravity CLI statusLine bridge -> delegates to universal multi-agent bridge.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
BRIDGE_PY="$SCRIPT_DIR/agent-statusline-bridge.py"
if [ ! -f "$BRIDGE_PY" ]; then
  BRIDGE_PY="${HOME}/.config/agy-fsd-dial/agent-statusline-bridge.py"
fi

exec /usr/bin/python3 "$BRIDGE_PY" --provider antigravity
