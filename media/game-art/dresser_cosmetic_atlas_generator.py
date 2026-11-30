# media/game-art/dresser_cosmetic_atlas_generator.py
# ============================================================
# As Above, So Below. As Within, So Without.
# The Future Dictates the Past and the Past is Always Present.
# ============================================================

"""Deterministic 4x4 dresser-cosmetic sprite atlas (Pillow only, no network).

This is an OPTIONAL raster art source for Godot/vault parity and art review.
The app's live dresser icons stay code-painted vectors (CosmeticIconPainter):
silhouette first, colour second. Each cell here mirrors that registry's
CosmeticShape + palette for the id listed in DresserCosmeticAtlasConfig, and
the one intentional same-silhouette pair (skin_pearl / skin_obsidian) is a
declared colourway, exactly as in the vector registry.

Usage:
    python media/game-art/dresser_cosmetic_atlas_generator.py
"""

from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent.parent
OUT = ROOT / "assets" / "game" / "sprites" / "dresser_cosmetics_v1.png"
CELL = 256
COLS = ROWS = 4
SIZE = CELL * COLS

# (catalog id, shape, fill, accent, rays, stack, ring)
# Palette values are copied from CosmeticArt._categoryPalette/_colourways.
ENTRIES = [
    ("body_soft_glow", "disc", "#818CF8", "#4338CA", 0, 0, False),
    ("body_ember", "flame", "#818CF8", "#4338CA", 0, 0, False),
    ("body_tide", "wave", "#818CF8", "#4338CA", 3, 0, False),
    ("body_starlit", "star", "#818CF8", "#4338CA", 6, 0, False),
    ("skin_pearl", "drop", "#F8FAFC", "#92400E", 0, 0, False),
    ("skin_obsidian", "drop", "#0F172A", "#FBBF24", 0, 0, False),
    ("face_calm", "lens", "#38BDF8", "#075985", 0, 0, False),
    ("face_fierce", "diamond", "#38BDF8", "#075985", 0, 0, False),
    ("hair_short_wave", "dome", "#475569", "#1E293B", 0, 0, False),
    ("hair_flame", "flame", "#475569", "#1E293B", 3, 0, False),
    ("top_hoodie_soft", "plate", "#64748B", "#334155", 0, 2, False),
    ("bottom_skirt_flow", "flare", "#1D4ED8", "#1E3A8A", 6, 0, False),
    ("shoes_boots_trail", "boot", "#78350F", "#451A03", 0, 0, False),
    ("head_crown_star", "arcCrown", "#0EA5E9", "#075985", 5, 0, False),
    ("jewelry_ring_bond", "ring", "#FCD34D", "#B45309", 2, 1, False),
    ("acc_lantern", "lantern", "#FB7185", "#9F1239", 0, 0, False),
]


def _rgba(hex_color: str, alpha: int = 255) -> tuple[int, int, int, int]:
    h = hex_color.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), alpha)


def _shape(draw: ImageDraw.ImageDraw, kind: str, cx: int, cy: int, r: int,
           fill: tuple[int, int, int, int], accent: tuple[int, int, int, int]) -> None:
    box = (cx - r, cy - r, cx + r, cy + r)
    if kind == "disc":
        draw.ellipse(box, fill=fill, outline=accent, width=5)
    elif kind == "flame":
        draw.polygon(
            [
                (cx, cy - r - 6), (cx + r * 0.55, cy - r * 0.15),
                (cx + r * 0.8, cy + r * 0.7), (cx + r * 0.35, cy + r),
                (cx - r * 0.35, cy + r), (cx - r * 0.8, cy + r * 0.7),
                (cx - r * 0.55, cy - r * 0.15),
            ],
            fill=fill, outline=accent, width=4,
        )
    elif kind == "wave":
        pts = [
            (int(cx - r + (2 * r * i / 32)),
             int(cy + math.sin(i / 32 * math.pi * 2) * r * 0.45))
            for i in range(33)
        ]
        draw.line(pts, fill=fill, width=18, joint="curve")
        draw.line(pts, fill=accent, width=4, joint="curve")
    elif kind == "star":
        pts = []
        for i in range(12):
            a = -math.pi / 2 + i * math.pi / 6
            rad = r if i % 2 == 0 else r * 0.46
            pts.append((int(cx + math.cos(a) * rad), int(cy + math.sin(a) * rad)))
        draw.polygon(pts, fill=fill, outline=accent, width=4)
    elif kind == "drop":
        draw.polygon(
            [(cx, cy - r - 6), (cx + r * 0.72, cy + r * 0.35),
             (cx - r * 0.72, cy + r * 0.35)],
            fill=fill,
        )
        draw.ellipse((cx - r * 0.72, cy - r * 0.2, cx + r * 0.72, cy + r),
                     fill=fill, outline=accent, width=4)
    elif kind == "lens":
        draw.ellipse(box, fill=fill, outline=accent, width=5)
        draw.ellipse((cx - r * 0.4, cy - r * 0.22, cx + r * 0.4, cy + r * 0.22),
                     fill=accent)
    elif kind == "diamond":
        draw.polygon(
            [(cx, cy - r), (cx + r, cy), (cx, cy + r), (cx - r, cy)],
            fill=fill, outline=accent, width=4,
        )
    elif kind == "dome":
        draw.pieslice((cx - r, cy - r, cx + r, cy + r), 180, 360,
                      fill=fill, outline=accent, width=4)
    elif kind == "plate":
        draw.rounded_rectangle((cx - r, cy - r * 0.8, cx + r, cy + r * 0.8),
                               radius=18, fill=fill, outline=accent, width=5)
        draw.line((cx - r * 0.6, cy, cx + r * 0.6, cy), fill=accent, width=5)
    elif kind == "flare":
        draw.polygon(
            [(cx - r * 0.3, cy - r * 0.8), (cx + r * 0.3, cy - r * 0.8),
             (cx + r, cy + r), (cx - r, cy + r)],
            fill=fill, outline=accent, width=4,
        )
    elif kind == "boot":
        draw.polygon(
            [(cx - r * 0.5, cy - r), (cx + r * 0.35, cy - r),
             (cx + r * 0.35, cy + r * 0.3), (cx + r, cy + r * 0.35),
             (cx + r, cy + r * 0.8), (cx - r * 0.5, cy + r * 0.8)],
            fill=fill, outline=accent, width=4,
        )
    elif kind == "arcCrown":
        draw.arc((cx - r, cy - r, cx + r, cy + r), 195, 345,
                 fill=fill, width=16)
        for dx in (-r * 0.6, 0, r * 0.6):
            draw.polygon(
                [(cx + dx - 14, cy - r * 0.55), (cx + dx, cy - r - 8),
                 (cx + dx + 14, cy - r * 0.55)],
                fill=fill, outline=accent, width=3,
            )
    elif kind == "ring":
        draw.ellipse(box, outline=fill, width=16)
        draw.ellipse((cx - r + 5, cy - r + 5, cx + r - 5, cy + r - 5),
                     outline=accent, width=3)
    elif kind == "lantern":
        draw.rounded_rectangle((cx - r * 0.7, cy - r * 0.6,
                                cx + r * 0.7, cy + r * 0.9),
                               radius=12, fill=fill, outline=accent, width=4)
        draw.arc((cx - r * 0.4, cy - r - 12, cx + r * 0.4, cy + r * 0.2),
                 180, 360, fill=accent, width=5)
    else:
        raise ValueError(f"unknown shape: {kind}")


def _tile(entry: tuple) -> Image.Image:
    _, kind, fill_hex, accent_hex, rays, stack, ring = entry
    fill = _rgba(fill_hex)
    accent = _rgba(accent_hex)
    tile = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    draw = ImageDraw.Draw(tile)
    cx = cy = CELL // 2
    r = 68

    if stack:
        for i in range(stack, 0, -1):
            _shape(draw, kind, cx, cy + 14 * i, r,
                   _rgba(accent_hex, 150), _rgba(accent_hex, 90))
    _shape(draw, kind, cx, cy, r, fill, accent)

    if rays:
        for i in range(rays):
            a = -math.pi / 2 + i * 2 * math.pi / rays
            px = int(cx + math.cos(a) * (r + 20))
            py = int(cy + math.sin(a) * (r + 20))
            draw.ellipse((px - 7, py - 7, px + 7, py + 7), fill=accent)
    if ring:
        draw.ellipse((cx - r - 24, cy - r - 24, cx + r + 24, cy + r + 24),
                     outline=accent, width=4)
    return tile


def main() -> None:
    if len(ENTRIES) != COLS * ROWS:
        raise SystemExit("entry count must match the 4x4 atlas")
    canvas = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    for index, entry in enumerate(ENTRIES):
        col, row = index % COLS, index // COLS
        canvas.alpha_composite(_tile(entry), (col * CELL, row * CELL))
    OUT.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(OUT, format="PNG", optimize=True)
    print(f"wrote {OUT} ({OUT.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
