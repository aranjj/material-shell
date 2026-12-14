"""Build a local foreground layer from the wallpaper's edge colors."""
import hashlib
import sys
import tempfile
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter, ImageOps


def foreground(path):
    custom = Path.home() / ".config/hyprquickshell/depth" / (path.name + ".png")
    if custom.is_file():
        return custom
    key = hashlib.sha256(f"v1:{path}:{path.stat().st_mtime_ns}".encode()).hexdigest()
    folder = Path.home() / ".cache/hyprquickshell/depth"
    target = folder / (key + ".png")
    if target.is_file():
        return target
    folder.mkdir(parents=True, exist_ok=True)
    with Image.open(path) as source:
        source.thumbnail((2560, 1600))
        image = ImageOps.exif_transpose(source).convert("RGB")
    sample = image.copy()
    sample.thumbnail((640, 480))
    rgb = np.asarray(sample.filter(ImageFilter.GaussianBlur(2)), dtype=np.float32)
    edge = np.concatenate([rgb[0], rgb[-1], rgb[:, 0], rgb[:, -1]])
    distance = np.linalg.norm(rgb - np.median(edge, axis=0), axis=2)
    cutoff = max(12, np.percentile(distance, 73))
    alpha = np.clip((distance - cutoff) / max(12, cutoff * .35), 0, 1)
    mask = Image.fromarray((alpha * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(1.2))
    image.putalpha(mask.resize(image.size, Image.Resampling.BILINEAR))
    with tempfile.NamedTemporaryFile(dir=folder) as tmp:
        image.save(tmp, format="PNG", compress_level=2)
        tmp.flush()
        try:
            target.hardlink_to(tmp.name)
        except FileExistsError:
            pass
    return target


if __name__ == "__main__":
    print(foreground(Path(sys.argv[1])).as_uri())
