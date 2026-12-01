#!/usr/bin/env python3
"""
One-Click Painless Multi-Agent Connector for GoldenMountainToken (日照金山).

Designed for marketplace end-users:
  - Scans the Mac for installed AI agents (Antigravity, Claude Code, Codex, WorkBuddy/CodeBuddy,
    CodexBar, usage-cli).
  - Safely attaches the non-intrusive statusLine bridge hook to supported CLIs without
    clobbering existing user settings (backs up settings.json before editing).
  - Triggers an immediate multi-agent sync so desktop mountains light up right away.

Usage:
  connect-agents.py --status [--json]
  connect-agents.py --apply [--flavor universal|antigravity|claude|codex|grok|workbuddy] [--force-hooks]
"""
import argparse
import glob
import json
import os
import shutil
import subprocess
import sys

CFG_DIR = os.path.expanduser("~/.config/agy-fsd-dial")
PROVIDERS_DIR = os.path.join(CFG_DIR, "providers")
BRIDGE_PY = os.path.join(CFG_DIR, "agent-statusline-bridge.py")
SYNC_PY = os.path.join(CFG_DIR, "agent-hub-sync.py")


def find_bin(names, extras=()):
    for p in extras:
        ep = os.path.expanduser(p)
        if ep and os.path.isfile(ep) and os.access(ep, os.X_OK):
            return ep
    for n in names:
        f = shutil.which(n)
        if f:
            return f
    return ""


def detect_environment() -> dict:
    agy_bin = find_bin(["agy"], ("~/.local/bin/agy", "/opt/homebrew/bin/agy", "/usr/local/bin/agy"))
    claude_bin = find_bin(["claude"], ("~/.local/bin/claude", "/opt/homebrew/bin/claude", "/usr/local/bin/claude"))
    codex_bin = find_bin(["codex"], ("~/.local/bin/codex", "/opt/homebrew/bin/codex", "/usr/local/bin/codex"))
    codebuddy_bin = find_bin(["codebuddy"], ("~/.local/bin/codebuddy", "/opt/homebrew/bin/codebuddy", "/usr/local/bin/codebuddy"))
    codexbar_bin = find_bin(
        ["codexbar", "CodexBarCLI"],
        ("/opt/homebrew/bin/codexbar", "/usr/local/bin/codexbar", "/Applications/CodexBar.app/Contents/Helpers/CodexBarCLI"),
    )
    usage_bin = find_bin(["usage"], ("~/.local/bin/usage", "/opt/homebrew/bin/usage", "/usr/local/bin/usage"))

    codex_logs = bool(glob.glob(os.path.expanduser("~/.codex/sessions/**/rollout-*.jsonl"), recursive=True))

    return {
        "antigravity": {
            "detected": bool(agy_bin or os.path.isdir(os.path.expanduser("~/.gemini/antigravity-cli")) or os.path.isdir("/Applications/Antigravity.app")),
            "cli": agy_bin,
            "settings_path": os.path.expanduser("~/.gemini/antigravity-cli/settings.json"),
            "hook_supported": True,
            "hook_command": f"/usr/bin/python3 {BRIDGE_PY} --provider antigravity",
        },
        "claude": {
            "detected": bool(claude_bin or os.path.isdir(os.path.expanduser("~/.claude"))),
            "cli": claude_bin,
            "settings_path": os.path.expanduser("~/.claude/settings.json"),
            "hook_supported": True,
            "hook_command": f"/usr/bin/python3 {BRIDGE_PY} --provider claude",
        },
        "workbuddy": {
            "detected": bool(codebuddy_bin or os.path.isdir(os.path.expanduser("~/.codebuddy")) or os.path.isdir("/Applications/WorkBuddy.app")),
            "cli": codebuddy_bin,
            "settings_path": os.path.expanduser("~/.codebuddy/settings.json"),
            "hook_supported": True,
            "hook_command": f"/usr/bin/python3 {BRIDGE_PY} --provider workbuddy",
        },
        "codex": {
            "detected": bool(codex_bin or codex_logs or os.path.isdir(os.path.expanduser("~/.codex"))),
            "cli": codex_bin,
            "local_logs": codex_logs,
            "hook_supported": False,
        },
        "codexbar": {
            "detected": bool(codexbar_bin),
            "cli": codexbar_bin,
            "unlocks": ["claude", "codex", "grok", "antigravity", "cursor", "copilot"],
        },
        "usage_cli": {
            "detected": bool(usage_bin),
            "cli": usage_bin,
            "unlocks": ["claude", "codex", "grok", "antigravity"],
        },
    }


def _ensure_scripts_deployed():
    here = os.path.dirname(os.path.abspath(__file__))
    os.makedirs(CFG_DIR, exist_ok=True)
    os.makedirs(PROVIDERS_DIR, exist_ok=True)
    for fname in ("agent-statusline-bridge.py", "agent-hub-sync.py", "agy-live-sync.py", "agy-statusline-bridge.sh", "connect-agents.py"):
        src = os.path.join(here, fname)
        dst = os.path.join(CFG_DIR, fname)
        if os.path.isfile(src) and os.path.abspath(src) != os.path.abspath(dst):
            shutil.copy2(src, dst)
            os.chmod(dst, 0o755)


def _merge_statusline_hook(settings_path: str, command: str, provider: str, force: bool = False) -> str:
    """Safely add statusLine hook without overwriting an unrelated custom user statusLine."""
    os.makedirs(os.path.dirname(settings_path), exist_ok=True)
    data = {}
    if os.path.isfile(settings_path):
        try:
            with open(settings_path, "r", encoding="utf-8") as f:
                loaded = json.load(f)
                if isinstance(loaded, dict):
                    data = loaded
        except Exception:
            return "skipped_invalid_json"

        existing = data.get("statusLine")
        if isinstance(existing, dict):
            existing_cmd = str(existing.get("command") or "")
            is_ours = ("agy-fsd-dial" in existing_cmd) or ("agent-statusline-bridge" in existing_cmd)
            if existing_cmd and not is_ours and not force:
                return "preserved_existing_custom_statusline"
        elif existing and not force:
            return "preserved_existing_custom_statusline"

        # Backup before first edit
        bak = settings_path + ".gmt.bak"
        if not os.path.exists(bak):
            try:
                shutil.copy2(settings_path, bak)
            except Exception:
                pass

    hook_obj = {"type": "command", "command": command}
    if provider == "antigravity":
        hook_obj["enabled"] = True
        hook_obj["stack_with_default"] = True

    data["statusLine"] = hook_obj
    tmp = f"{settings_path}.tmp.{os.getpid()}"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
    os.replace(tmp, settings_path)
    return "connected"


def main() -> int:
    ap = argparse.ArgumentParser(description="GoldenMountainToken One-Click Multi-Agent Connector")
    ap.add_argument("--status", action="store_true", help="Inspect detected agents without changing files")
    ap.add_argument("--apply", action="store_true", help="Attach non-intrusive statusLine hooks and run initial sync")
    ap.add_argument("--flavor", default="universal", help="universal | antigravity | claude | codex | grok | workbuddy")
    ap.add_argument("--force-hooks", action="store_true", help="Replace pre-existing non-GoldenMountain statusLine hooks")
    ap.add_argument("--json", action="store_true", help="Output JSON")
    args = ap.parse_args()

    flavor = (args.flavor or "universal").strip().lower()
    env = detect_environment()

    actions = {}
    if args.apply:
        _ensure_scripts_deployed()
        targets = ["antigravity", "claude", "workbuddy"] if flavor in ("universal", "all") else [flavor]
        for prov in targets:
            info = env.get(prov)
            if not info or not info.get("hook_supported"):
                continue
            if not info.get("detected"):
                actions[prov] = "not_installed"
                continue
            actions[prov] = _merge_statusline_hook(
                info["settings_path"],
                info["hook_command"],
                provider=prov,
                force=args.force_hooks,
            )

        # Trigger immediate sync
        sync_target = SYNC_PY if os.path.isfile(SYNC_PY) else os.path.join(os.path.dirname(os.path.abspath(__file__)), "agent-hub-sync.py")
        sync_rc = -1
        sync_out = ""
        if os.path.isfile(sync_target):
            proc = subprocess.run(
                [sys.executable, sync_target, "--force", "--flavor", flavor],
                capture_output=True,
                text=True,
                timeout=30,
            )
            sync_rc = proc.returncode
            sync_out = (proc.stdout or "").strip()
        actions["sync"] = {"exit_code": sync_rc, "output": sync_out}

    result = {"flavor": flavor, "detected": env, "actions": actions}
    if args.json:
        print(json.dumps(result, ensure_ascii=False, indent=2))
        return 0

    print(f"🏔  GoldenMountainToken Agent Connector (flavor={flavor})")
    for name in ("antigravity", "claude", "codex", "workbuddy", "codexbar", "usage_cli"):
        info = env[name]
        mark = "✅" if info["detected"] else "⚪"
        extra = f" -> {actions[name]}" if name in actions else ""
        print(f"  {mark} {name:12s} {'detected' if info['detected'] else 'not found'}{extra}")
    if "sync" in actions:
        s = actions["sync"]
        print(f"🔄 Initial sync: exit={s['exit_code']} {s['output']}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
