#!/usr/bin/env python3
"""Interim home_color_sort.png drawn with the stdlib only.

Both art generators were unavailable when this ticket was built (agy quota
exhausted, image-tool credential error), so this flat, chunky placeholder
keeps the Home Hub tile distinct from Shape Sorter's until the Warm
Picture-Book version is generated and signed off. 648x498 RGBA PNG.
"""
import struct
import zlib

W, H = 648, 498
OUTLINE = (90, 64, 50, 255)  # Deep Walnut #5A4032
WOOD = (215, 168, 110, 255)
WOOD_DARK = (196, 148, 92, 255)
CREAM = (250, 244, 230, 255)
CREAM_EDGE = (240, 226, 200, 255)
RED = (229, 57, 53, 255)
BLUE = (30, 136, 229, 255)
YELLOW = (255, 202, 40, 255)
GREEN = (67, 160, 71, 255)
TAN = (217, 168, 110, 255)
TAN_DARK = (186, 138, 82, 255)
WHITE = (255, 255, 255, 255)

px = [[WOOD] * W for _ in range(H)]


def inside_ellipse(x, y, cx, cy, rx, ry):
    return ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1.0


def draw_ellipse(cx, cy, rx, ry, color, outline=True):
    for y in range(max(0, cy - ry - 1), min(H, cy + ry + 2)):
        for x in range(max(0, cx - rx - 1), min(W, cx + rx + 2)):
            if inside_ellipse(x, y, cx, cy, rx, ry):
                px[y][x] = color
            elif outline and inside_ellipse(x, y, cx, cy, rx + 3, ry + 3):
                px[y][x] = OUTLINE


def draw_rect(x0, y0, x1, y1, color, outline=False, lw=3):
    for y in range(max(0, y0), min(H, y1 + 1)):
        for x in range(max(0, x0), min(W, x1 + 1)):
            px[y][x] = color
    if outline:
        for x in range(max(0, x0), min(W, x1 + 1)):
            for dy in range(lw):
                if 0 <= y0 + dy < H:
                    px[y0 + dy][x] = OUTLINE
                if 0 <= y1 - dy < H:
                    px[y1 - dy][x] = OUTLINE
        for y in range(max(0, y0), min(H, y1 + 1)):
            for dx in range(lw):
                if 0 <= x0 + dx < W:
                    px[y][x0 + dx] = OUTLINE
                if 0 <= x1 - dx < W:
                    px[y][x1 - dx] = OUTLINE


def draw_rounded_rect(x0, y0, x1, y1, r, color, outline=True):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            if x - x0 < r and y - y0 < r and not inside_ellipse(x, y, x0 + r, y0 + r, r, r):
                continue
            if x1 - x < r and y - y0 < r and not inside_ellipse(x, y, x1 - r, y0 + r, r, r):
                continue
            if x - x0 < r and y1 - y < r and not inside_ellipse(x, y, x0 + r, y1 - r, r, r):
                continue
            if x1 - x < r and y1 - y < r and not inside_ellipse(x, y, x1 - r, y1 - r, r, r):
                continue
            px[y][x] = color
    if outline:
        # stitched tan border inset, then walnut outline on the edge
        for x in range(x0 + 10, x1 - 9):
            px[y0 + 10][x] = TAN_DARK
            px[y1 - 10][x] = TAN_DARK
        for y in range(y0 + 10, y1 - 9):
            px[y][x0 + 10] = TAN_DARK
            px[y][x1 - 10] = TAN_DARK


def draw_basket(cx, rim_y, color):
    """Open basket: trapezoid-ish body, colored rim ellipse, sample disc."""
    top_w, bot_w = 84, 64
    top_y, bot_y = rim_y + 6, rim_y + 118
    for y in range(top_y, bot_y + 1):
        t = (y - top_y) / max(1, bot_y - top_y)
        half = top_w - (top_w - bot_w) * t
        for x in range(int(cx - half), int(cx + half) + 1):
            px[y][x] = TAN
        px[y][int(cx - half)] = OUTLINE
        px[y][int(cx + half)] = OUTLINE
        if y % 22 == 0:  # plank lines
            px[y][int(cx - half + 8)] = TAN_DARK
            px[y][int(cx + half - 8)] = TAN_DARK
    draw_ellipse(cx, rim_y, top_w + 4, 18, color)  # rim
    draw_ellipse(cx, rim_y, top_w - 14, 11, CREAM, outline=False)  # interior
    draw_ellipse(cx, rim_y, 16, 7, color, outline=False)  # sample disc


# Wood floorboards: horizontal plank seams.
for y in range(0, H, 62):
    for x in range(W):
        px[y][x] = WOOD_DARK

# Cream playmat.
draw_rounded_rect(38, 34, W - 39, H - 35, 36, CREAM)

# Three color baskets across the top.
draw_basket(150, 130, RED)
draw_basket(324, 130, BLUE)
draw_basket(498, 130, GREEN)

# A row of loose colorful pieces in front.
draw_ellipse(150, 382, 42, 42, RED)
draw_ellipse(262, 382, 42, 42, YELLOW)
draw_ellipse(374, 382, 42, 42, BLUE)
draw_ellipse(486, 382, 42, 42, GREEN)
# Highlight dots on the pieces.
for cx in (150, 262, 374, 486):
    draw_ellipse(cx - 13, 369, 9, 9, WHITE, outline=False)

raw = b"".join(
    b"\x00" + b"".join(bytes(px[y][x]) for x in range(W)) for y in range(H)
)


def chunk(tag, data):
    body = tag + data
    return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)


png = (
    b"\x89PNG\r\n\x1a\n"
    + chunk(b"IHDR", struct.pack(">IIBBBBB", W, H, 8, 6, 0, 0, 0))
    + chunk(b"IDAT", zlib.compress(raw, 9))
    + chunk(b"IEND", b"")
)
with open("home_color_sort.png", "wb") as f:
    f.write(png)
print("wrote home_color_sort.png", len(png), "bytes")
