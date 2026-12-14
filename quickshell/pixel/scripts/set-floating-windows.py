#!/usr/bin/env python3
"""Toggle Pixel's Hyprland floating window titlebar plugin."""
import json
from pathlib import Path
import subprocess
import sys
import time

HOME = Path.home()
CONFIG = HOME / ".config/hyprquickshell/config.json"
LOADER = HOME / ".config/quickshell/pixel/scripts/load-titlebars.py"
PLUGIN = HOME / ".local/lib/pixel-shell/titlebars.so"


def hyprctl(*args):
    return subprocess.check_output(["hyprctl", *args], text=True, timeout=8).strip()


def enabled_in_config():
    try:
        config = json.loads(CONFIG.read_text())
    except (OSError, ValueError):
        return True
    modules = config.get("modules", {}) if isinstance(config, dict) else {}
    return modules.get("floatingWindows", True) is not False if isinstance(modules, dict) else True


if len(sys.argv) != 2 or sys.argv[1] not in {"on", "off"}:
    sys.exit("usage: set-floating-windows.py on|off")

want_enabled = sys.argv[1] == "on"
try:
    # ConfigService writes asynchronously. Wait briefly for the saved choice so
    # rapid toggles cannot apply a stale state.
    for _ in range(20):
        if enabled_in_config() == want_enabled:
            break
        time.sleep(0.1)
    if enabled_in_config() != want_enabled:
        raise RuntimeError("shell setting did not reach config.json")

    plugins = json.loads(hyprctl("plugin", "list", "-j"))
    loaded = any(plugin.get("name") == "hyprbars" for plugin in plugins)
    if want_enabled:
        if LOADER.is_file():
            result = subprocess.run(["python3", str(LOADER)], timeout=15)
            if result.returncode:
                raise RuntimeError("titlebar loader failed")
    elif loaded:
        result = hyprctl("plugin", "unload", str(PLUGIN))
        if result != "ok":
            raise RuntimeError(result)
except (OSError, ValueError, subprocess.SubprocessError, RuntimeError) as exc:
    print(f"Pixel floating window decorations: {exc}", file=sys.stderr)
    sys.exit(1)
