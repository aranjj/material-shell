#!/usr/bin/env python3
"""Convert full-color app icons into monochrome white+alpha mask PNGs for Material You tinting."""

import hashlib
import json
import os
import subprocess
import sys
import tempfile
from PIL import Image


def load_rgba(src_path: str, size: int = 96) -> Image.Image:
    if src_path.startswith("file://"):
        src_path = src_path[7:]
    ext = os.path.splitext(src_path)[1].lower()
    if ext in (".svg", ".svgz"):
        with tempfile.NamedTemporaryFile(suffix=".png", delete=False) as tf:
            tmp_png = tf.name
        try:
            subprocess.run(
                ["rsvg-convert", "-w", str(size), "-h", str(size), src_path, "-o", tmp_png],
                check=True,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
            with Image.open(tmp_png) as im:
                return im.convert("RGBA")
        finally:
            if os.path.exists(tmp_png):
                os.unlink(tmp_png)
    with Image.open(src_path) as im:
        im = im.convert("RGBA")
        if im.size != (size, size):
            im = im.resize((size, size), Image.Resampling.LANCZOS)
        return im


def make_mask(src_path: str, out_path: str, size: int = 96) -> None:
    im = load_rgba(src_path, size=size)
    px = list(getattr(im, "get_flattened_data", im.getdata)())
    w, h = im.size

    # Sample an inner-border ring (skipping rounded outer corners) to detect solid-box icons
    border_lumas = []
    m0 = max(2, int(w * 0.12))
    m1 = min(w - 3, int(w * 0.88))
    for y in range(m0, m1):
        for x in range(m0, m1):
            if x in (m0, m1 - 1) or y in (m0, m1 - 1):
                r, g, b, a = px[y * w + x]
                if a >= 180:
                    luma = 0.299 * r + 0.587 * g + 0.114 * b
                    border_lumas.append(luma)

    has_solid_bg = False
    bg_luma = 0.0
    if len(border_lumas) >= max(16, int((m1 - m0) * 2)):
        sorted_l = sorted(border_lumas)
        bg_luma = sorted_l[len(sorted_l) // 2]
        near_count = sum(1 for v in border_lumas if abs(v - bg_luma) < 28.0)
        if near_count / len(border_lumas) >= 0.45:
            has_solid_bg = True

    out_px = []
    if has_solid_bg:
        dists = []
        max_d = 0.0
        for r, g, b, a in px:
            if a < 16:
                dists.append((0.0, 0))
                continue
            luma = 0.299 * r + 0.587 * g + 0.114 * b
            d = abs(luma - bg_luma)
            if d > max_d:
                max_d = d
            dists.append((d, a))

        if max_d >= 36.0:
            denom = max(36.0, max_d * 0.70)
            for d, a in dists:
                if a < 16 or d < 28.0:
                    out_px.append((255, 255, 255, 0))
                else:
                    fg = min(1.0, (d - 28.0) / denom)
                    alpha = int(round(a * fg))
                    out_px.append((255, 255, 255, alpha))
        else:
            has_solid_bg = False

    if not has_solid_bg:
        # Cutout/transparent icon: preserve silhouette with gentle luminance shading
        for r, g, b, a in px:
            if a < 8:
                out_px.append((255, 255, 255, 0))
            else:
                luma = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0
                shade = 0.62 + 0.38 * luma
                out_px.append((255, 255, 255, int(round(a * shade))))

    out_im = Image.new("RGBA", (w, h))
    out_im.putdata(out_px)

    # Tight-crop to core foreground (alpha >= 80) so faint outer box shadows don't shrink the glyph
    bbox = out_im.getchannel("A").point(lambda v: 255 if v >= 80 else 0).getbbox()
    if bbox:
        cropped = out_im.crop(bbox)
        cw, ch = cropped.size
        target = int(size * 0.94)
        scale = min(target / max(1, cw), target / max(1, ch))
        nw = max(1, int(round(cw * scale)))
        nh = max(1, int(round(ch * scale)))
        resized = cropped.resize((nw, nh), Image.Resampling.LANCZOS)
        canvas = Image.new("RGBA", (size, size), (255, 255, 255, 0))
        canvas.paste(resized, ((size - nw) // 2, (size - nh) // 2))
        out_im = canvas

    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    tmp_out = out_path + ".tmp"
    out_im.save(tmp_out, format="PNG")
    os.replace(tmp_out, out_path)


def resolve_icon_source(src: str) -> str:
    s = (src or "").strip()
    if s.startswith("file://"):
        s = s[7:]
    if s.startswith("/") and os.path.isfile(s):
        return s
    # Handle image://icon/<name> or bare icon name
    name = s
    if name.startswith("image://"):
        parts = name.split("/")
        name = parts[-1].split("?")[0] if parts else ""
    if not name:
        return ""
    roots = [
        os.path.expanduser("~/.local/share/icons"),
        "/usr/share/icons/hicolor",
        "/usr/share/pixmaps",
        "/usr/share/icons",
    ]
    preferred_exts = (".svg", ".png", ".webp", ".xpm")
    for base_dir in roots:
        if not os.path.isdir(base_dir):
            continue
        for ext in preferred_exts:
            direct = os.path.join(base_dir, name + ext)
            if os.path.isfile(direct):
                return direct
        # Walk common hicolor size subdirs
        for sub in ("scalable/apps", "256x256/apps", "128x128/apps", "96x96/apps", "64x64/apps", "48x48/apps", "apps"):
            for ext in preferred_exts:
                cand = os.path.join(base_dir, sub, name + ext)
                if os.path.isfile(cand):
                    return cand
    return ""


def run_batch(cache_dir: str, sources: list) -> dict:
    os.makedirs(cache_dir, exist_ok=True)
    result = {}
    for src in sources:
        if not src or not isinstance(src, str):
            continue
        fs_path = resolve_icon_source(src)
        if not fs_path:
            continue
        digest = hashlib.sha1(("v3:" + fs_path).encode("utf-8")).hexdigest()[:16]
        out_path = os.path.join(cache_dir, f"{digest}.png")
        if not os.path.isfile(out_path):
            try:
                make_mask(fs_path, out_path)
            except Exception:
                continue
        if os.path.isfile(out_path):
            result[src] = "file://" + out_path
    return result


if __name__ == "__main__":
    if len(sys.argv) >= 4 and sys.argv[1] == "--batch":
        cache_dir = sys.argv[2]
        try:
            srcs = json.loads(sys.argv[3])
        except Exception:
            srcs = []
        print(json.dumps(run_batch(cache_dir, srcs if isinstance(srcs, list) else [])))
    elif len(sys.argv) >= 3:
        make_mask(sys.argv[1], sys.argv[2])
    else:
        sys.exit(2)
