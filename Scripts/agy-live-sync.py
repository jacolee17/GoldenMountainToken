#!/usr/bin/env python3
"""
Zero-hang, 0-token official Antigravity CLI statusLine sync helper.
Waits until agy emits the quota-populated statusLine frame (typically ~2.5s),
then immediately terminates the child process group (hard 8.5s watchdog).
"""
import json
import os
import pty
import select
import shutil
import signal
import sys
import time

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

AGY_BIN = find_agy_bin()
DEST = os.path.expanduser("~/.config/agy-fsd-dial/quota_snapshot.json")
LOCK = os.path.expanduser("~/.config/agy-fsd-dial/.sync.lock")

def has_fresh_quota(prev_mtime: float) -> bool:
    if not os.path.exists(DEST):
        return False
    if os.path.getmtime(DEST) <= prev_mtime + 0.01:
        return False
    try:
        with open(DEST, "r", encoding="utf-8") as f:
            d = json.load(f)
        return isinstance(d.get("quota"), dict) and len(d["quota"]) > 0
    except Exception:
        return False

def main() -> int:
    force = "--force" in sys.argv[1:]
    if not AGY_BIN or not os.path.exists(AGY_BIN):
        sys.stderr.write("AGY_NOT_FOUND\n")
        return 1

    now = time.time()
    if not force and os.path.exists(LOCK) and (now - os.path.getmtime(LOCK) < 15.0):
        return 0
    try:
        os.makedirs(os.path.dirname(LOCK), exist_ok=True)
        with open(LOCK, "w") as lf:
            lf.write(str(os.getpid()))
    except Exception:
        pass

    prev_mtime = os.path.getmtime(DEST) if os.path.exists(DEST) else 0.0
    pid, fd = pty.fork()
    if pid == 0:
        try:
            os.setsid()
        except Exception:
            pass
        os.environ["TERM"] = "xterm-256color"
        os.environ["PATH"] = os.path.expanduser("~/.local/bin") + ":/opt/homebrew/bin:/usr/local/bin:" + os.environ.get("PATH", "")
        os.execv(AGY_BIN, [AGY_BIN])
        os._exit(1)

    start = time.time()
    got_quota = False
    timeout_sec = 10.5 if force else 8.5
    try:
        while time.time() - start < timeout_sec:
            r, _, _ = select.select([fd], [], [], 0.2)
            if r:
                try:
                    os.read(fd, 8192)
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
        try:
            if os.path.exists(LOCK):
                os.remove(LOCK)
        except Exception:
            pass

    return 0 if got_quota else 2

if __name__ == "__main__":
    sys.exit(main())
