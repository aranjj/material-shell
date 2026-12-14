"""Build an original Xcursor pointer with Matugen colors and retain other cursor shapes."""
from pathlib import Path
from PIL import Image, ImageDraw
import os
import re
import subprocess
import sys
import tempfile


def build(theme, fill, edge, fallback):
    folder = Path.home() / ".local/share/icons" / theme
    cursors = folder / "cursors"
    cursors.mkdir(parents=True, exist_ok=True)
    (folder / "index.theme").write_text(f"[Icon Theme]\nName={theme}\nInherits={fallback}\n")
    with tempfile.TemporaryDirectory() as tmp:
        spec = []
        for size in (20, 24, 30, 32, 40, 48, 64):
            image = Image.new("RGBA", (192, 192))
            draw = ImageDraw.Draw(image)
            points = [(14,12),(146,105),(90,111),(66,165)]
            draw.polygon(points, fill)
            draw.line(points + points[:1], edge, 13, joint="curve")
            image.resize((size,size),Image.Resampling.LANCZOS).save(Path(tmp) / f"{size}.png")
            spec.append(f"{size} {size//14} {size//16} {size}.png")
        Path(tmp,"cursor.cfg").write_text("\n".join(spec)+"\n")
        subprocess.run(["xcursorgen","cursor.cfg","pointer.cur"], cwd=tmp, check=True)
        for name in ("left_ptr","default","arrow","top_left_arrow"):
            (cursors / name).write_bytes(Path(tmp,"pointer.cur").read_bytes())


if __name__ == "__main__":
    fill, edge = sys.argv[1:3]
    fallback = os.getenv("XCURSOR_THEME") or "breeze_cursors"
    if not re.fullmatch(r"[a-zA-Z0-9_.-]+",fallback) or fallback.startswith("MaterialShell-"):
        fallback = "breeze_cursors"
    size = os.getenv("XCURSOR_SIZE") or "24"
    theme = fallback
    if fill != "off":
        state = Path.home() / ".local/share/icons/.material-shell-slot"
        theme = "MaterialShell-B" if state.exists() and state.read_text() == "MaterialShell-A" else "MaterialShell-A"
        build(theme, fill, edge, fallback)
        state.write_text(theme)
    subprocess.run(["hyprctl","setcursor",theme,size],check=True)
