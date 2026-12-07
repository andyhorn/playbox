#!/usr/bin/env python3
"""Process generated Warm Picture-Book artwork via ImageMagick 7 (`magick`).

- `sprite`: perimeter flood-fill background removal (preserving interior white/cream
  details like windows and highlights), gentle alpha feathering, tight trim with
  clean transparent padding, and aspect-preserving resize.
- `backdrop`: aspect-fill cover resize to exact target dimensions (default 1366x1024).
- `icon`: aspect-fill square resize to exact target dimensions (default 1024x1024).
"""

from __future__ import annotations

import argparse
import shutil
import subprocess
import sys
from pathlib import Path


def find_magick() -> str:
    for candidate in ("/opt/homebrew/bin/magick", shutil.which("magick")):
        if candidate and Path(candidate).exists():
            return str(candidate)
    sys.exit("Error: ImageMagick 7 (`magick`) is required.")


def process_sprite(magick: str, src: Path, dst: Path, width: int, height: int) -> None:
    dst.parent.mkdir(parents=True, exist_ok=True)
    # Add a 2px pure-white border so floodfill from (0,0) always reaches all 4 edges,
    # floodfill near-white background to transparent, gently smooth alpha fringe,
    # trim bounding box, add 14px transparent margin, and fit inside WxH.
    cmd = [
        magick,
        str(src),
        "-alpha",
        "set",
        "-bordercolor",
        "white",
        "-border",
        "2x2",
        "-fuzz",
        "10%",
        "-fill",
        "none",
        "-draw",
        "color 0,0 floodfill",
        "-shave",
        "2x2",
        "-channel",
        "A",
        "-morphology",
        "Erode",
        "Disk:0.7",
        "-blur",
        "0x0.6",
        "-level",
        "15%,95%",
        "+channel",
        "-trim",
        "+repage",
        "-bordercolor",
        "none",
        "-border",
        "16x16",
        "-resize",
        f"{width}x{height}>",
        "-strip",
        f"PNG32:{dst}",
    ]
    subprocess.run(cmd, check=True)


def process_cover(magick: str, src: Path, dst: Path, width: int, height: int) -> None:
    dst.parent.mkdir(parents=True, exist_ok=True)
    cmd = [
        magick,
        str(src),
        "-resize",
        f"{width}x{height}^",
        "-gravity",
        "center",
        "-extent",
        f"{width}x{height}",
        "-strip",
        f"PNG24:{dst}",
    ]
    subprocess.run(cmd, check=True)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("mode", choices=["sprite", "backdrop", "icon"])
    parser.add_argument("src", type=Path)
    parser.add_argument("dst", type=Path)
    parser.add_argument("--width", type=int, default=640)
    parser.add_argument("--height", type=int, default=640)
    args = parser.parse_args()

    magick = find_magick()
    if args.mode == "sprite":
        process_sprite(magick, args.src, args.dst, args.width, args.height)
    else:
        process_cover(magick, args.src, args.dst, args.width, args.height)
    print(f"Processed {args.mode} -> {args.dst}")


if __name__ == "__main__":
    main()
