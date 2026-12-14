#!/usr/bin/env python3
"""Load Pixel's native titlebars after Hyprland starts, for the built ABI only."""
import json
from pathlib import Path
import subprocess
import sys

EXPECTED_ABI = "11cbc6c577b84ffb1edf4df3fc5b6128c3ae6947_aq_0.16_hu_0.14_hg_0.8_hc_0.1_hlg_0.6"
PLUGIN = Path.home() / ".local/lib/pixel-shell/titlebars.so"
CONFIG = Path.home() / ".config/hyprquickshell/config.json"


def hyprctl(*args):
    return subprocess.check_output(["hyprctl", *args], text=True, timeout=8)


try:
    if CONFIG.is_file():
        config = json.loads(CONFIG.read_text())
        modules = config.get("modules", {}) if isinstance(config, dict) else {}
        if isinstance(modules, dict) and modules.get("floatingWindows") is False:
            sys.exit(0)
    if not PLUGIN.is_file():
        sys.exit(0)
    version = json.loads(hyprctl("version", "-j"))
    if version.get("abiHash") != EXPECTED_ABI:
        print("Pixel titlebars: Hyprland ABI changed; rebuild the plugin before loading it.", file=sys.stderr)
        sys.exit(0)
    if any(p.get("name") == "hyprbars" for p in json.loads(hyprctl("plugin", "list", "-j"))):
        sys.exit(0)
    result = hyprctl("plugin", "load", str(PLUGIN)).strip()
    if result != "ok":
        raise RuntimeError(result)
except (OSError, ValueError, subprocess.SubprocessError, RuntimeError) as exc:
    print(f"Pixel titlebars: {exc}", file=sys.stderr)
    sys.exit(1)
