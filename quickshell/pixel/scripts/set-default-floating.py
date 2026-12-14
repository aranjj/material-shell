#!/usr/bin/env python3
"""Wait for ConfigService defaultFloating flush and reload Hyprland window rules."""
import json
from pathlib import Path
import subprocess
import sys
import time

CONFIG = Path.home() / ".config/hyprquickshell/config.json"


def enabled_in_config():
    try:
        config = json.loads(CONFIG.read_text())
    except (OSError, ValueError):
        return False
    modules = config.get("modules", {}) if isinstance(config, dict) else {}
    return bool(modules.get("defaultFloating", False)) if isinstance(modules, dict) else False


if len(sys.argv) != 2 or sys.argv[1] not in {"on", "off"}:
    sys.exit("usage: set-default-floating.py on|off")

want_enabled = sys.argv[1] == "on"
for _ in range(20):
    if enabled_in_config() == want_enabled:
        break
    time.sleep(0.1)

subprocess.run(["hyprctl", "reload"], check=False, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
