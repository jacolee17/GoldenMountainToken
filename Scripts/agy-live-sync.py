#!/usr/bin/env python3
"""
Backward-compatible entrypoint for LaunchAgents and existing callers.
Delegates directly to agent-hub-sync.py.
"""
import os
import sys

here = os.path.dirname(os.path.abspath(__file__))
target = os.path.join(here, "agent-hub-sync.py")
if not os.path.isfile(target):
    target = os.path.expanduser("~/.config/agy-fsd-dial/agent-hub-sync.py")

os.execv(sys.executable, [sys.executable, target, *sys.argv[1:]])
