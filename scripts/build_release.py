#!/usr/bin/env python3
"""
Portable release builder for Factorio Mod Portal (mods.factorio.com).

Validates info.json, changelog.txt, and thumbnail.png against Factorio 2.1
Mod Portal standards, and builds <name>_<version>.zip with a clean single
root folder (excluding repository and development files).

Usage:
    python scripts/build_release.py
    python scripts/build_release.py --out-dir /path/to/output
    python scripts/build_release.py --regenerate-thumbnail
"""
from __future__ import annotations

import argparse
import json
import math
import os
import struct
import zipfile
from pathlib import Path

MOD_DIR = Path(__file__).resolve().parent.parent

EXCLUDE_DIRS = {
    ".git",
    ".github",
    ".vscode",
    ".idea",
    "__pycache__",
    "dist",
    "scripts",
}
EXCLUDE_FILES = {
    ".gitignore",
    ".gitattributes",
    ".DS_Store",
    "Thumbs.db",
    "desktop.ini",
}
EXCLUDE_EXTS = {".zip", ".bak", ".tmp", ".swp", ".pyc"}
REQUIRED_FILES = [
    "info.json",
    "thumbnail.png",
    "changelog.txt",
    "LICENSE",
    "README.md",
    "data.lua",
    "control.lua",
    "settings.lua",
]


def _lerp(a: int, b: int, t: float) -> int:
    return int(a + (b - a) * t)


def generate_thumbnail(out_path: Path) -> None:
    """Regenerate the 144x144 thumbnail.png (requires Pillow)."""
    from PIL import Image, ImageChops, ImageDraw, ImageFilter

    size = 144
    scale = 4
    s = size * scale  # 576x576 supersampled

    bg = Image.new("RGBA", (s, s), (0, 0, 0, 255))
    px = bg.load()
    for y in range(s):
        for x in range(s):
            diag = (x + y) / (2.0 * s)
            t = max(0.0, min(1.0, (diag - 0.44) / 0.14))
            t = t * t * (3 - 2 * t)
            dy = y / s
            day_r, day_g, day_b = _lerp(42, 92, dy), _lerp(88, 134, dy), _lerp(152, 186, dy)
            night_r, night_g, night_b = _lerp(24, 16, dy), _lerp(36, 26, dy), _lerp(68, 52, dy)
            px[x, y] = (_lerp(day_r, night_r, t), _lerp(day_g, night_g, t), _lerp(day_b, night_b, t), 255)

    # Diagonal twilight sheen
    sheen = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    ImageDraw.Draw(sheen).line([(0, s), (s, 0)], fill=(255, 240, 200, 90), width=10)
    sheen = sheen.filter(ImageFilter.GaussianBlur(8))
    bg = Image.alpha_composite(bg, sheen)

    # Top-left: Golden Sun
    sun = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    ds = ImageDraw.Draw(sun)
    scx, scy = int(s * 0.29), int(s * 0.29)
    r_core, r_in, r_out = 66, 86, 128
    for i in range(8):
        ang = i * math.pi / 4
        x1, y1 = scx + math.cos(ang) * r_in, scy + math.sin(ang) * r_in
        x2, y2 = scx + math.cos(ang) * r_out, scy + math.sin(ang) * r_out
        ds.line([(x1, y1), (x2, y2)], fill=(255, 204, 64, 255), width=20)
        ds.ellipse((x1 - 10, y1 - 10, x1 + 10, y1 + 10), fill=(255, 204, 64, 255))
        ds.ellipse((x2 - 10, y2 - 10, x2 + 10, y2 + 10), fill=(255, 204, 64, 255))
    ds.ellipse((scx - r_core, scy - r_core, scx + r_core, scy + r_core), fill=(255, 168, 32, 255))
    r_inner = int(r_core * 0.78)
    ds.ellipse((scx - r_inner, scy - r_inner, scx + r_inner, scy + r_inner), fill=(255, 232, 108, 255))
    ds.ellipse((scx - 30, scy - 30, scx + 4, scy + 4), fill=(255, 250, 210, 215))

    sun_glow = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    sun_glow.paste((255, 195, 50, 255), (0, 0), sun.split()[3].point(lambda a: int(a * 0.65)))
    sun_glow = sun_glow.filter(ImageFilter.GaussianBlur(24))
    bg = Image.alpha_composite(bg, sun_glow)
    bg = Image.alpha_composite(bg, sun)

    # Bottom-right: Crescent Moon + Stars
    moon = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    dm = ImageDraw.Draw(moon)
    mcx, mcy, mr = int(s * 0.69), int(s * 0.70), 86
    dm.ellipse((mcx - mr, mcy - mr, mcx + mr, mcy + mr), fill=(138, 192, 255, 255))
    mr_in = int(mr * 0.90)
    dm.ellipse((mcx - mr_in, mcy - mr_in, mcx + mr_in, mcy + mr_in), fill=(228, 242, 255, 255))

    cut = Image.new("L", (s, s), 255)
    kx, ky, kr = mcx + mr * 0.38, mcy - mr * 0.22, mr * 0.84
    ImageDraw.Draw(cut).ellipse((kx - kr, ky - kr, kx + kr, ky + kr), fill=0)
    moon.putalpha(ImageChops.multiply(moon.split()[3], cut))

    moon_glow = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    moon_glow.paste((120, 185, 255, 255), (0, 0), moon.split()[3].point(lambda a: int(a * 0.65)))
    moon_glow = moon_glow.filter(ImageFilter.GaussianBlur(22))
    bg = Image.alpha_composite(bg, moon_glow)
    bg = Image.alpha_composite(bg, moon)

    stars = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    dst = ImageDraw.Draw(stars)
    for (sx, sy, ro, ri, col) in [
        (s * 0.83, s * 0.44, 20, 6, (255, 246, 185, 255)),
        (s * 0.46, s * 0.84, 16, 5, (215, 238, 255, 245)),
        (s * 0.86, s * 0.64, 12, 4, (215, 238, 255, 230)),
        (s * 0.60, s * 0.44, 11, 3.5, (255, 248, 205, 220)),
    ]:
        pts = [
            (
                sx + math.cos(i * math.pi / 4) * (ro if i % 2 == 0 else ri),
                sy + math.sin(i * math.pi / 4) * (ro if i % 2 == 0 else ri),
            )
            for i in range(8)
        ]
        dst.polygon(pts, fill=col)
    bg = Image.alpha_composite(bg, stars)

    # Bottom-left: Planet HUD slot badge
    badge = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    dp = ImageDraw.Draw(badge)
    bx1, by1, bx2, by2 = 44, s - 156, 156, s - 44
    dp.rounded_rectangle(
        (bx1, by1, bx2, by2),
        radius=14,
        fill=(38, 40, 44, 230),
        outline=(140, 146, 156, 220),
        width=5,
    )
    pcx, pcy, pr = (bx1 + bx2) // 2, (by1 + by2) // 2, 36
    dp.ellipse((pcx - pr, pcy - pr, pcx + pr, pcy + pr), fill=(48, 124, 202, 255))
    dp.ellipse((pcx - 24, pcy - 20, pcx + 6, pcy + 8), fill=(84, 168, 86, 255))
    dp.ellipse((pcx - 4, pcy + 2, pcx + 26, pcy + 26), fill=(96, 174, 88, 255))
    dp.ellipse((pcx - pr, pcy - pr, pcx + pr, pcy + pr), outline=(210, 235, 255, 160), width=3)
    bg = Image.alpha_composite(bg, badge)

    # Factorio industrial metallic border
    border = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    db = ImageDraw.Draw(border)
    db.rectangle((0, 0, s - 1, s - 1), outline=(34, 36, 40, 255), width=16)
    db.rectangle((10, 10, s - 11, s - 11), outline=(228, 168, 68, 210), width=6)
    bg = Image.alpha_composite(bg, border)

    out = bg.resize((size, size), Image.Resampling.LANCZOS)
    out.save(out_path, "PNG")
    print(f"[OK] Generated thumbnail: {out_path} ({out.size[0]}x{out.size[1]} {out.mode})")


def validate_png_size(path: Path, expected: tuple[int, int] = (144, 144)) -> None:
    data = path.read_bytes()
    if len(data) < 24 or data[:8] != b"\x89PNG\r\n\x1a\n" or data[12:16] != b"IHDR":
        raise ValueError(f"{path} is not a valid PNG file")
    width, height = struct.unpack(">II", data[16:24])
    if (width, height) != expected:
        raise ValueError(f"{path} must be {expected[0]}x{expected[1]}, got {width}x{height}")
    print(f"[OK] thumbnail.png valid ({width}x{height} PNG)")


def validate_changelog(path: Path, expected_version: str) -> None:
    lines = path.read_text(encoding="utf-8").splitlines()
    if not lines or lines[0] != "-" * 99:
        raise ValueError(f"First line of {path} must be exactly 99 dashes")
    if len(lines) < 2 or lines[1] != f"Version: {expected_version}":
        raise ValueError(f"Line 2 of {path} must be 'Version: {expected_version}', got {lines[1]!r}")
    for idx, line in enumerate(lines, 1):
        if "\t" in line:
            raise ValueError(f"Tab character found in {path} line {idx}")
        if line.endswith(" "):
            raise ValueError(f"Trailing whitespace found in {path} line {idx}")
    print(f"[OK] changelog.txt syntax valid ({len(lines)} lines, top version {expected_version})")


def build_zip(out_dir: Path) -> Path:
    info = json.loads((MOD_DIR / "info.json").read_text(encoding="utf-8"))
    mod_name = info["name"]
    mod_version = info["version"]
    root_name = f"{mod_name}_{mod_version}"

    for req in REQUIRED_FILES:
        if not (MOD_DIR / req).is_file():
            raise FileNotFoundError(f"Missing required file: {req}")

    validate_changelog(MOD_DIR / "changelog.txt", mod_version)
    validate_png_size(MOD_DIR / "thumbnail.png", (144, 144))

    out_dir.mkdir(parents=True, exist_ok=True)
    zip_path = out_dir / f"{root_name}.zip"

    count = 0
    with zipfile.ZipFile(zip_path, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as zf:
        for dirpath, dirnames, filenames in os.walk(MOD_DIR):
            dirnames[:] = sorted(d for d in dirnames if d not in EXCLUDE_DIRS)
            for fn in sorted(filenames):
                if fn in EXCLUDE_FILES or Path(fn).suffix.lower() in EXCLUDE_EXTS:
                    continue
                full = Path(dirpath) / fn
                rel = full.relative_to(MOD_DIR).as_posix()
                zf.write(full, f"{root_name}/{rel}")
                count += 1

    with zipfile.ZipFile(zip_path, "r") as zf:
        bad = zf.testzip()
        if bad is not None:
            raise RuntimeError(f"Corrupted ZIP entry: {bad}")
        names = zf.namelist()
        if not all(n.startswith(root_name + "/") for n in names):
            raise RuntimeError("ZIP entries must share a single root folder")
        for must_have in (f"{root_name}/info.json", f"{root_name}/thumbnail.png"):
            if must_have not in names:
                raise RuntimeError(f"Missing {must_have} in ZIP")

    size_kb = zip_path.stat().st_size / 1024.0
    print(f"[OK] Built release ZIP: {zip_path} ({count} files, {size_kb:.1f} KB)")
    return zip_path


def main() -> None:
    parser = argparse.ArgumentParser(description="Build Factorio Mod Portal release ZIP.")
    parser.add_argument(
        "--out-dir",
        type=Path,
        default=MOD_DIR / "dist",
        help="Output directory for the release ZIP (default: ./dist)",
    )
    parser.add_argument(
        "--regenerate-thumbnail",
        action="store_true",
        help="Regenerate thumbnail.png using Pillow before packaging",
    )
    args = parser.parse_args()

    if args.regenerate_thumbnail:
        generate_thumbnail(MOD_DIR / "thumbnail.png")

    build_zip(args.out_dir.resolve())


if __name__ == "__main__":
    main()
