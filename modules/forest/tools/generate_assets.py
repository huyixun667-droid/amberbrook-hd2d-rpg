#!/usr/bin/env python3
"""
100% Original Pixel-Art Texture & Mystic Forest BGM Generator
for Stage 4: Forest Trail Exploration & HD-2D Rendering Pack.
"""
import math
import os
import random
import struct
import wave
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
TEX_DIR = ROOT / "assets" / "textures"
AUDIO_DIR = ROOT / "assets" / "audio"
TEX_DIR.mkdir(parents=True, exist_ok=True)
AUDIO_DIR.mkdir(parents=True, exist_ok=True)


def clamp(v, lo, hi):
    return max(lo, min(hi, v))


def lerp_col(c1, c2, t):
    t = clamp(t, 0.0, 1.0)
    return tuple(int(round(c1[i] + (c2[i] - c1[i]) * t)) for i in range(len(c1)))


def hash2(x, y, seed=0):
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def value_noise_tile(w, h, scale, seed=0):
    arr = np.zeros((h, w), dtype=np.float32)
    gx = max(1, w // scale)
    gy = max(1, h // scale)
    grid = np.zeros((gy, gx), dtype=np.float32)
    for y in range(gy):
        for x in range(gx):
            grid[y, x] = hash2(x, y, seed)
    for y in range(h):
        fy = (y / float(h)) * gy
        y0 = int(math.floor(fy)) % gy
        y1 = (y0 + 1) % gy
        ty = fy - math.floor(fy)
        sy = ty * ty * (3.0 - 2.0 * ty)
        for x in range(w):
            fx = (x / float(w)) * gx
            x0 = int(math.floor(fx)) % gx
            x1 = (x0 + 1) % gx
            tx = fx - math.floor(fx)
            sx = tx * tx * (3.0 - 2.0 * tx)
            v00 = grid[y0, x0]
            v10 = grid[y0, x1]
            v01 = grid[y1, x0]
            v11 = grid[y1, x1]
            v0 = v00 * (1.0 - sx) + v10 * sx
            v1 = v01 * (1.0 - sx) + v11 * sx
            arr[y, x] = v0 * (1.0 - sy) + v1 * sy
    return arr


def save_px(img: Image.Image, name: str):
    out = TEX_DIR / name
    img.save(out)
    print(f"Saved {out} ({img.size[0]}x{img.size[1]})")


# ---------------------------------------------------------------------------
# 1. Forest Floor (Mossy Woodland Soil, Pine Needles, Clover) - 128x128 tile
# ---------------------------------------------------------------------------
def gen_ground_forest_floor():
    w, h = 128, 128
    n1 = value_noise_tile(w, h, 32, 11)
    n2 = value_noise_tile(w, h, 16, 23)
    n3 = value_noise_tile(w, h, 8, 37)
    n = n1 * 0.5 + n2 * 0.32 + n3 * 0.18

    palette = [
        (22, 34, 29),   # deep forest shadow moss
        (30, 48, 38),   # dark woodland moss
        (41, 66, 47),   # mid emerald moss
        (56, 86, 56),   # lush moss highlight
        (74, 104, 65),  # sunlit grass tip
    ]
    soil_col = (44, 37, 30)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 255))
    px = img.load()
    rng = random.Random(42)

    for y in range(h):
        for x in range(w):
            v = n[y, x]
            # Bayer 2x2 subtle dithering for crisp pixel-art look
            bayer = ((x & 1) * 2 + (y & 1)) * 0.04 - 0.06
            idx = clamp(int((v + bayer) * len(palette)), 0, len(palette) - 1)
            c = palette[idx]
            if v < 0.28 and (x + y) % 3 == 0:
                c = lerp_col(c, soil_col, 0.5)
            px[x, y] = (*c, 255)

    # Add pixel grass blades, tiny ferns, and clover specks
    for _ in range(180):
        x = rng.randrange(w)
        y = rng.randrange(h)
        blade_col = rng.choice([(66, 102, 62), (82, 122, 72), (48, 78, 52), (55, 92, 68)])
        px[x, y] = (*blade_col, 255)
        px[x, (y - 1) % h] = (*lerp_col(blade_col, (104, 142, 86), 0.35), 255)
        if rng.random() < 0.5:
            px[(x + 1) % w, y] = (*blade_col, 255)

    # Tiny fallen leaves / amber twigs
    for _ in range(28):
        x = rng.randrange(w)
        y = rng.randrange(h)
        leaf = rng.choice([(92, 68, 42), (110, 78, 45), (72, 54, 38)])
        px[x, y] = (*leaf, 255)
        px[(x + 1) % w, (y + rng.choice([-1, 0, 1])) % h] = (*leaf, 255)

    save_px(img, "ground_forest_floor.png")


# ---------------------------------------------------------------------------
# 2. Mossy Cobblestone Forest Trail - 128x128 tile
# ---------------------------------------------------------------------------
def gen_ground_moss_cobble():
    w, h = 128, 128
    img = Image.new("RGBA", (w, h), (33, 52, 38, 255))
    draw = ImageDraw.Draw(img)
    rng = random.Random(104)

    # Base mossy mortar
    n = value_noise_tile(w, h, 16, 77)
    px = img.load()
    for y in range(h):
        for x in range(w):
            v = n[y, x]
            c = lerp_col((28, 44, 34), (56, 84, 52), v)
            px[x, y] = (*c, 255)

    # Hand-placed irregular flagstones with tiled wrapping
    stones = []
    rows = 6
    cols = 5
    cell_h = h // rows
    cell_w = w // cols
    for r in range(rows):
        offset_x = (cell_w // 2) if (r % 2 == 1) else 0
        for c_idx in range(cols):
            cx = (c_idx * cell_w + offset_x + rng.randint(-3, 3)) % w
            cy = (r * cell_h + rng.randint(-2, 2)) % h
            sw = rng.randint(cell_w - 6, cell_w - 2)
            sh = rng.randint(cell_h - 5, cell_h - 2)
            tint = rng.randint(-12, 14)
            stones.append((cx, cy, sw, sh, tint))

    for cx, cy, sw, sh, tint in stones:
        base = (clamp(96 + tint, 65, 130), clamp(102 + tint, 70, 132), clamp(108 + tint, 75, 138))
        hi = tuple(clamp(v + 24, 0, 255) for v in base)
        shd = tuple(clamp(v - 28, 0, 255) for v in base)
        for ox in (-w, 0, w):
            for oy in (-h, 0, h):
                x0 = cx - sw // 2 + ox
                y0 = cy - sh // 2 + oy
                x1 = x0 + sw
                y1 = y0 + sh
                if x1 < 0 or y1 < 0 or x0 >= w or y0 >= h:
                    continue
                draw.rounded_rectangle([x0, y0, x1, y1], radius=3, fill=base, outline=shd)
                # Top-left pixel highlight rim
                draw.line([(x0 + 2, y0 + 1), (x1 - 2, y0 + 1)], fill=hi)
                draw.line([(x0 + 1, y0 + 2), (x0 + 1, y1 - 3)], fill=hi)
                # Pixel speckle inside stone
                for _ in range(6):
                    sx = rng.randint(x0 + 2, max(x0 + 2, x1 - 2))
                    sy = rng.randint(y0 + 2, max(y0 + 2, y1 - 2))
                    if 0 <= sx < w and 0 <= sy < h:
                        px[sx, sy] = (*(hi if rng.random() < 0.45 else shd), 255)

    # Creeping moss tufts over stone edges
    for _ in range(110):
        x = rng.randrange(w)
        y = rng.randrange(h)
        mc = rng.choice([(46, 78, 48), (62, 98, 58), (78, 118, 66)])
        px[x, y] = (*mc, 255)
        if rng.random() < 0.65:
            px[(x + 1) % w, y] = (*mc, 255)
        if rng.random() < 0.45:
            px[x, (y + 1) % h] = (*lerp_col(mc, (32, 54, 38), 0.4), 255)

    save_px(img, "ground_moss_cobble.png")


# ---------------------------------------------------------------------------
# 3. Ancient Tree Bark (Tileable 64x128)
# ---------------------------------------------------------------------------
def gen_bark_ancient_tree():
    w, h = 64, 128
    n1 = value_noise_tile(w, h, 8, 201)
    n2 = value_noise_tile(w, h, 16, 207)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 255))
    px = img.load()
    rng = random.Random(211)

    for y in range(h):
        for x in range(w):
            # Vertical gnarled ridges
            ridge = math.sin((x / w) * math.tau * 7.0 + n2[y, x] * 4.5) * 0.5 + 0.5
            v = ridge * 0.65 + n1[y, x] * 0.35
            if v < 0.25:
                c = (32, 24, 22)
            elif v < 0.5:
                c = (54, 40, 34)
            elif v < 0.78:
                c = (78, 58, 47)
            else:
                c = (102, 78, 62)
            # Moss streaks growing up from base and crevices
            moss_mask = (1.0 - y / float(h)) * 0.4 + (1.0 - ridge) * 0.35 + n2[y, x] * 0.3
            if y > h * 0.65 and moss_mask > 0.62:
                c = lerp_col(c, (54, 92, 56), 0.75)
            elif moss_mask > 0.86:
                c = lerp_col(c, (62, 98, 60), 0.6)
            px[x, y] = (*c, 255)

    for _ in range(90):
        x = rng.randrange(w)
        y = rng.randrange(h)
        px[x, y] = (24, 18, 17, 255)

    save_px(img, "bark_ancient_tree.png")


# ---------------------------------------------------------------------------
# 4. Crisp Pixel-Art Canopy Foliage Cluster (96x96 RGBA)
# ---------------------------------------------------------------------------
def gen_canopy_foliage():
    w, h = 96, 96
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    rng = random.Random(307)

    # Multi-puff layered painterly pixel foliage clusters
    puffs = []
    for _ in range(42):
        ang = rng.uniform(0, math.tau)
        rad = rng.uniform(0, 28)
        cx = int(w * 0.5 + math.cos(ang) * rad * 1.15)
        cy = int(h * 0.52 + math.sin(ang) * rad * 0.92)
        r = rng.randint(9, 17)
        puffs.append((cy, cx, r))
    puffs.sort()  # draw top-to-bottom or layered

    # Dark outline silhouette pass
    for cy, cx, r in puffs:
        draw.ellipse([cx - r - 1, cy - r - 1, cx + r + 1, cy + r + 1], fill=(14, 28, 26, 255))

    # Deep shadow leaves
    for cy, cx, r in puffs:
        draw.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(22, 46, 39, 255))

    # Mid foliage shifted slightly upward
    for cy, cx, r in puffs:
        shade_t = clamp(1.0 - (cy / float(h)), 0.0, 1.0)
        col = lerp_col((30, 62, 48), (48, 92, 62), shade_t)
        draw.ellipse([cx - r + 1, cy - r, cx + r - 1, cy + r - 2], fill=(*col, 255))

    # Top sunlit/moonlit highlight leaf clusters
    for cy, cx, r in puffs:
        if cy < h * 0.68:
            hi = lerp_col((58, 108, 72), (96, 154, 104), clamp(1.0 - cy / (h * 0.72), 0.0, 1.0))
            draw.ellipse([cx - r // 2, cy - r + 1, cx + r // 2 + 1, cy - 1], fill=(*hi, 255))

    # Crisp pixel leaf dither details
    px = img.load()
    for _ in range(320):
        x = rng.randint(6, w - 7)
        y = rng.randint(6, h - 7)
        if px[x, y][3] > 0:
            if y < h * 0.55 and rng.random() < 0.45:
                px[x, y] = (112, 174, 120, 255)
            elif rng.random() < 0.5:
                px[x, y] = (18, 36, 32, 255)

    save_px(img, "foliage_canopy.png")


# ---------------------------------------------------------------------------
# 5. Mossy Ancient Stone / Boulder & Altar Carved Stone (128x128)
# ---------------------------------------------------------------------------
def gen_mossy_stone():
    w, h = 128, 128
    n1 = value_noise_tile(w, h, 32, 401)
    n2 = value_noise_tile(w, h, 16, 409)
    n3 = value_noise_tile(w, h, 8, 419)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 255))
    px = img.load()
    for y in range(h):
        for x in range(w):
            v = n1[y, x] * 0.5 + n2[y, x] * 0.3 + n3[y, x] * 0.2
            c = lerp_col((58, 66, 74), (126, 134, 142), v)
            # Cracks
            if abs(n2[y, x] - 0.5) < 0.025:
                c = (38, 44, 52)
            # Top moss cap
            moss = (1.0 - y / float(h)) * 0.75 + n2[y, x] * 0.4
            if moss > 0.72:
                c = lerp_col((44, 78, 48), (84, 124, 68), clamp((moss - 0.72) * 3.0, 0.0, 1.0))
            px[x, y] = (*c, 255)
    save_px(img, "stone_mossy.png")


def gen_altar_rune_stone():
    w, h = 128, 128
    albedo = Image.new("RGBA", (w, h), (68, 76, 86, 255))
    emissive = Image.new("RGBA", (w, h), (0, 0, 0, 255))
    n1 = value_noise_tile(w, h, 16, 503)
    apx = albedo.load()
    for y in range(h):
        for x in range(w):
            v = n1[y, x]
            c = lerp_col((54, 62, 74), (106, 114, 126), v)
            # Carved horizontal ashlar bands
            if y % 32 == 0 or y % 32 == 1:
                c = (36, 42, 52)
            elif y % 32 == 2:
                c = (128, 136, 148)
            apx[x, y] = (*c, 255)

    ad = ImageDraw.Draw(albedo)
    ed = ImageDraw.Draw(emissive)
    # Recessed ancient border frame
    ad.rectangle([10, 10, w - 11, h - 11], outline=(38, 46, 56, 255), width=3)
    ad.rectangle([14, 14, w - 15, h - 15], outline=(118, 128, 140, 255), width=1)

    # Mystical geometric forest spirit runes (cyan-aqua + gold accents)
    rune_cyan = (88, 245, 255, 255)
    rune_core = (210, 255, 255, 255)
    rune_gold = (255, 214, 102, 255)

    # Central diamond & tree-of-life sigil
    cx, cy = w // 2, h // 2
    pts = [(cx, 24), (w - 28, cy), (cx, h - 24), (28, cy), (cx, 24)]
    ad.line(pts, fill=rune_cyan, width=3)
    ed.line(pts, fill=rune_cyan, width=3)
    ed.line(pts, fill=rune_core, width=1)

    # Inner vertical spirit axis & branches
    for seg in [
        [(cx, 32), (cx, h - 32)],
        [(cx, 48), (cx - 16, 38)],
        [(cx, 48), (cx + 16, 38)],
        [(cx, 66), (cx - 20, 56)],
        [(cx, 66), (cx + 20, 56)],
        [(cx, 84), (cx - 14, 76)],
        [(cx, 84), (cx + 14, 76)],
    ]:
        ad.line(seg, fill=rune_cyan, width=2)
        ed.line(seg, fill=rune_cyan, width=2)

    # Corner gold rune dots
    for px_c, py_c in [(24, 24), (w - 24, 24), (24, h - 24), (w - 24, h - 24), (cx, cy)]:
        ad.ellipse([px_c - 4, py_c - 4, px_c + 4, py_c + 4], fill=rune_gold)
        ed.ellipse([px_c - 4, py_c - 4, px_c + 4, py_c + 4], fill=rune_gold)

    save_px(albedo, "altar_rune_stone.png")
    save_px(emissive, "altar_rune_stone_emissive.png")


# ---------------------------------------------------------------------------
# 6. Weathered Wooden Bridge Planks (128x128)
# ---------------------------------------------------------------------------
def gen_wood_planks():
    w, h = 128, 128
    img = Image.new("RGBA", (w, h), (78, 52, 36, 255))
    n = value_noise_tile(w, h, 8, 601)
    px = img.load()
    plank_h = 16
    for y in range(h):
        p_idx = y // plank_h
        local_y = y % plank_h
        tint = ((p_idx * 19) % 17) - 8
        for x in range(w):
            grain = math.sin(x * 0.14 + n[y, x] * 4.0 + p_idx * 2.1) * 0.5 + 0.5
            base = (
                clamp(94 + tint + int(grain * 18), 40, 150),
                clamp(66 + tint + int(grain * 14), 28, 120),
                clamp(44 + tint + int(grain * 10), 20, 95),
            )
            if local_y == 0 or local_y == plank_h - 1:
                base = (34, 22, 16)
            elif local_y == 1:
                base = tuple(clamp(v + 20, 0, 255) for v in base)
            # Moss on edges of bridge planks
            if (x < 10 or x > w - 11) and n[y, x] > 0.52:
                base = lerp_col(base, (58, 96, 54), 0.72)
            px[x, y] = (*base, 255)

    # Nail heads
    draw = ImageDraw.Draw(img)
    for p_idx in range(h // plank_h):
        ny = p_idx * plank_h + 7
        for nx in (12, w - 14):
            draw.rectangle([nx, ny, nx + 2, ny + 2], fill=(42, 44, 48, 255))
            draw.point((nx, ny), fill=(118, 124, 132, 255))

    save_px(img, "wood_bridge_planks.png")


# ---------------------------------------------------------------------------
# 7. Bioluminescent Flora Sprites (with paired emissive masks!)
# ---------------------------------------------------------------------------
def gen_flora_cyan_mushrooms():
    """Cluster of graceful glowing cyan-blue mushrooms with dark outline & bright gills."""
    w, h = 64, 64
    albedo = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    emissive = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ad = ImageDraw.Draw(albedo)
    ed = ImageDraw.Draw(emissive)

    # (stem_x, stem_base_y, cap_x, cap_y, cap_rx, cap_ry)
    mushrooms = [
        (20, 60, 17, 37, 11, 7),
        (45, 60, 48, 41, 10, 6),
        (32, 60, 32, 22, 16, 10),
        (13, 60, 10, 50, 6, 4),
        (52, 60, 55, 51, 6, 4),
    ]

    # Soft mossy clump at base
    ad.ellipse([10, 54, 54, 63], fill=(24, 52, 40, 255))
    ad.ellipse([14, 55, 50, 62], fill=(38, 76, 54, 255))

    for sx, sy, cx, cy, rx, ry in mushrooms:
        # Stem with subtle curve
        for t_i in range(20):
            t = t_i / 19.0
            px_s = int(sx + (cx - sx) * t + math.sin(t * math.pi) * (1.5 if cx >= sx else -1.5))
            py_s = int(sy + (cy + ry // 2 - sy) * t)
            sw = max(2, int(3.5 - t * 1.2))
            ad.ellipse([px_s - sw, py_s - 2, px_s + sw, py_s + 2], fill=(145, 220, 232, 255))
            ad.ellipse([px_s - sw + 1, py_s - 2, px_s + sw - 1, py_s + 1], fill=(205, 248, 255, 255))
            ed.ellipse([px_s - sw + 1, py_s - 1, px_s + sw - 1, py_s + 1], fill=(55, 195, 225, 255))

        # Glowing underside gills
        ad.ellipse([cx - rx, cy + 1, cx + rx, cy + ry // 2 + 3], fill=(120, 248, 255, 255))
        ed.ellipse([cx - rx + 1, cy + 1, cx + rx - 1, cy + ry // 2 + 2], fill=(150, 255, 255, 255))

        # Cap dark outline
        ad.pieslice([cx - rx - 1, cy - ry - 1, cx + rx + 1, cy + ry + 1], 180, 360, fill=(16, 52, 78, 255))
        # Cap outer deep turquoise-blue
        ad.pieslice([cx - rx, cy - ry, cx + rx, cy + ry], 180, 360, fill=(32, 168, 218, 255))
        ed.pieslice([cx - rx, cy - ry, cx + rx, cy + ry], 180, 360, fill=(28, 178, 235, 255))
        # Cap luminous mid-dome
        ad.pieslice([cx - rx + 2, cy - ry + 2, cx + rx - 2, cy + ry - 1], 180, 360, fill=(84, 238, 255, 255))
        ed.pieslice([cx - rx + 2, cy - ry + 2, cx + rx - 2, cy + ry - 1], 180, 360, fill=(92, 245, 255, 255))
        # Cap bright bioluminescent rim & spots
        ad.line([(cx - rx + 1, cy), (cx + rx - 1, cy)], fill=(215, 255, 255, 255), width=2)
        ed.line([(cx - rx + 1, cy), (cx + rx - 1, cy)], fill=(230, 255, 255, 255), width=2)
        for sp_ox, sp_oy in [(-rx // 2, -ry // 2), (0, -ry + 3), (rx // 2 - 1, -ry // 2 + 1)]:
            ad.ellipse([cx + sp_ox - 2, cy + sp_oy - 1, cx + sp_ox + 2, cy + sp_oy + 2], fill=(235, 255, 255, 255))
            ed.ellipse([cx + sp_ox - 2, cy + sp_oy - 1, cx + sp_ox + 2, cy + sp_oy + 2], fill=(255, 255, 255, 255))

    save_px(albedo, "flora_cyan_mushrooms.png")
    save_px(emissive, "flora_cyan_mushrooms_emissive.png")


def gen_flora_emerald_fern():
    """Glowing emerald crystal fern cluster with luminous veins and spore pearls."""
    w, h = 64, 64
    albedo = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    emissive = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ad = ImageDraw.Draw(albedo)
    ed = ImageDraw.Draw(emissive)

    fronds = [
        (-1.05, 42, -0.35),
        (-0.55, 50, -0.22),
        (0.0, 54, 0.05),
        (0.55, 49, 0.24),
        (1.05, 40, 0.36),
    ]
    base_x, base_y = 32, 60

    for ang, length, bend in fronds:
        pts = []
        for i in range(18):
            t = i / 17.0
            a = ang + bend * t
            fx = base_x + math.sin(a) * length * t
            fy = base_y - math.cos(a) * length * t
            pts.append((fx, fy, t))

        # Leaflets along frond
        for i in range(3, len(pts)):
            fx, fy, t = pts[i]
            leaf_len = (1.0 - abs(t - 0.45)) * 10.5
            nx = math.cos(ang + bend * t)
            ny = math.sin(ang + bend * t)
            for side in (-1, 1):
                lx = fx + side * nx * leaf_len
                ly = fy + side * ny * leaf_len - 2.0
                col = lerp_col((24, 118, 76), (92, 255, 168), t)
                ecol = lerp_col((14, 105, 64), (110, 255, 182), t)
                ad.line([(fx, fy), (lx, ly)], fill=(*col, 255), width=3)
                ed.line([(fx, fy), (lx, ly)], fill=(*ecol, 255), width=2)
                if i >= len(pts) - 5:
                    ad.point((int(lx), int(ly)), fill=(215, 255, 228, 255))
                    ed.point((int(lx), int(ly)), fill=(225, 255, 232, 255))

        # Glowing central spine vein
        spine = [(p[0], p[1]) for p in pts]
        ad.line(spine, fill=(135, 255, 188, 255), width=2)
        ed.line(spine, fill=(165, 255, 205, 255), width=2)
        # Luminous spore bead at tip
        tx, ty, _ = pts[-1]
        ad.ellipse([tx - 3, ty - 3, tx + 3, ty + 3], fill=(215, 255, 228, 255))
        ed.ellipse([tx - 3, ty - 3, tx + 3, ty + 3], fill=(235, 255, 240, 255))

    save_px(albedo, "flora_emerald_fern.png")
    save_px(emissive, "flora_emerald_fern_emissive.png")


def gen_flora_amber_blossom():
    """Warm golden-amber luminescent forest bellflower buds."""
    w, h = 64, 64
    albedo = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    emissive = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ad = ImageDraw.Draw(albedo)
    ed = ImageDraw.Draw(emissive)

    # Dark mossy leaf base
    for lx, ly, rx, ry in [(22, 54, 14, 6), (42, 54, 14, 6), (32, 56, 16, 6)]:
        ad.ellipse([lx - rx, ly - ry, lx + rx, ly + ry], fill=(26, 64, 44, 255))
        ad.ellipse([lx - rx + 2, ly - ry + 1, lx + rx - 2, ly + ry - 2], fill=(44, 96, 58, 255))

    stems = [
        (32, 56, 18, 28, 7),
        (32, 56, 33, 18, 9),
        (32, 56, 48, 30, 7),
    ]
    for sx, sy, bx, by, br in stems:
        mid_x = (sx + bx) * 0.5 + (4 if bx > sx else -4)
        mid_y = (sy + by) * 0.5 - 6
        pts = []
        for i in range(16):
            t = i / 15.0
            px_s = (1 - t) ** 2 * sx + 2 * (1 - t) * t * mid_x + t ** 2 * bx
            py_s = (1 - t) ** 2 * sy + 2 * (1 - t) * t * mid_y + t ** 2 * by
            pts.append((px_s, py_s))
        ad.line(pts, fill=(48, 92, 52, 255), width=2)

        # Glowing warm amber lantern-like flower bud
        ad.ellipse([bx - br - 1, by - br - 1, bx + br + 1, by + br + 1], fill=(138, 66, 18, 255))
        ad.ellipse([bx - br, by - br, bx + br, by + br], fill=(255, 162, 48, 255))
        ed.ellipse([bx - br, by - br, bx + br, by + br], fill=(255, 154, 42, 255))
        ad.ellipse([bx - br + 2, by - br + 2, bx + br - 2, by + br - 1], fill=(255, 224, 112, 255))
        ed.ellipse([bx - br + 2, by - br + 2, bx + br - 2, by + br - 1], fill=(255, 232, 132, 255))
        ad.ellipse([bx - 2, by - 2, bx + 2, by + 2], fill=(255, 252, 224, 255))
        ed.ellipse([bx - 2, by - 2, bx + 2, by + 2], fill=(255, 255, 235, 255))

    save_px(albedo, "flora_amber_blossom.png")
    save_px(emissive, "flora_amber_blossom_emissive.png")


# ---------------------------------------------------------------------------
# 8. Original Pixel-Art Traveler Sprite Sheet (4 dirs x 4 frames = 128x160)
#    Frame size: 32x40 (Row 0: Down, Row 1: Up, Row 2: Left, Row 3: Right)
# ---------------------------------------------------------------------------
def gen_traveler_sheet():
    fw, fh = 32, 40
    sheet = Image.new("RGBA", (fw * 4, fh * 4), (0, 0, 0, 0))
    draw = ImageDraw.Draw(sheet)

    outline = (24, 20, 32, 255)
    cloak_dark = (42, 74, 96, 255)
    cloak_mid = (64, 112, 138, 255)
    cloak_hi = (104, 162, 186, 255)
    scarf_warm = (214, 116, 62, 255)
    scarf_hi = (244, 164, 92, 255)
    hair_col = (88, 58, 44, 255)
    hair_hi = (132, 92, 68, 255)
    skin = (244, 210, 182, 255)
    skin_sh = (214, 174, 146, 255)
    boot = (58, 42, 34, 255)
    tunic = (224, 214, 192, 255)
    lantern_glow = (255, 216, 112, 255)

    for direction in range(4):  # 0=down, 1=up, 2=left, 3=right
        for frame in range(4):
            ox = frame * fw
            oy = direction * fh
            bob = -1 if frame in (1, 3) else 0
            stride = 0 if frame in (0, 2) else (2 if frame == 1 else -2)

            cx = ox + 16
            by = oy + 36

            # Soft pixel ground shadow
            draw.ellipse([cx - 8, oy + 34, cx + 8, oy + 39], fill=(10, 16, 22, 130))

            # Boots / Legs
            l_off = stride if direction in (0, 1) else -stride
            r_off = -stride if direction in (0, 1) else stride
            if direction in (0, 1):
                draw.rectangle([cx - 5, by - 5 + max(0, -l_off), cx - 1, by - 1 + max(0, -l_off)], fill=boot, outline=outline)
                draw.rectangle([cx + 1, by - 5 + max(0, -r_off), cx + 5, by - 1 + max(0, -r_off)], fill=boot, outline=outline)
            else:
                draw.rectangle([cx - 3 + l_off, by - 5, cx + 1 + l_off, by - 1], fill=boot, outline=outline)
                draw.rectangle([cx - 2 + r_off, by - 5, cx + 2 + r_off, by - 1], fill=boot, outline=outline)

            # Tunic + Traveler Cloak
            ty = oy + 17 + bob
            if direction == 0:  # Facing camera
                draw.polygon([(cx - 8, ty + 15), (cx - 6, ty + 1), (cx + 6, ty + 1), (cx + 8, ty + 15)], fill=cloak_mid, outline=outline)
                draw.rectangle([cx - 3, ty + 3, cx + 3, ty + 14], fill=tunic)
                draw.line([(cx - 5, ty + 4), (cx - 6, ty + 13)], fill=cloak_hi)
                draw.line([(cx + 5, ty + 4), (cx + 6, ty + 13)], fill=cloak_dark)
                # Warm scarf
                draw.rectangle([cx - 5, ty, cx + 5, ty + 4], fill=scarf_warm, outline=outline)
                draw.line([(cx - 4, ty + 1), (cx + 3, ty + 1)], fill=scarf_hi)
                # Small glowing belt lantern
                draw.rectangle([cx + 4, ty + 9, cx + 7, ty + 13], fill=lantern_glow, outline=outline)
            elif direction == 1:  # Facing away (North - walking into forest!)
                draw.polygon([(cx - 9, ty + 15), (cx - 6, ty + 1), (cx + 6, ty + 1), (cx + 9, ty + 15)], fill=cloak_mid, outline=outline)
                draw.polygon([(cx - 6, ty + 14), (cx - 4, ty + 3), (cx + 2, ty + 3), (cx + 4, ty + 14)], fill=cloak_hi)
                draw.polygon([(cx + 2, ty + 14), (cx + 3, ty + 3), (cx + 6, ty + 3), (cx + 8, ty + 14)], fill=cloak_dark)
                # Warm scarf & hood rim + small backpack
                draw.rectangle([cx - 6, ty, cx + 6, ty + 4], fill=scarf_warm, outline=outline)
                draw.rectangle([cx - 4, ty + 4, cx + 4, ty + 10], fill=(122, 82, 52, 255), outline=outline)
                draw.rectangle([cx - 2, ty + 5, cx + 2, ty + 7], fill=(178, 134, 84, 255))
                # Hanging travel lantern on right hip
                draw.rectangle([cx + 5, ty + 9, cx + 8, ty + 13], fill=lantern_glow, outline=outline)
            else:  # Left (2) or Right (3)
                flip = -1 if direction == 2 else 1
                draw.polygon([
                    (cx - 6 * flip, ty + 15),
                    (cx - 5 * flip, ty + 1),
                    (cx + 5 * flip, ty + 2),
                    (cx + 7 * flip, ty + 15)
                ], fill=cloak_mid, outline=outline)
                draw.rectangle([cx - 4, ty, cx + 4, ty + 4], fill=scarf_warm, outline=outline)
                # Trailing scarf tail
                sx0, sx1 = sorted((cx - 7 * flip, cx - 4 * flip))
                draw.rectangle([sx0, ty + 2, sx1, ty + 6], fill=scarf_hi)
                # Lantern in leading hand
                lx = cx + 5 * flip
                draw.rectangle([lx - 2, ty + 8, lx + 2, ty + 12], fill=lantern_glow, outline=outline)

            # Head & Hair
            hy = oy + 6 + bob
            draw.ellipse([cx - 6, hy, cx + 6, hy + 11], fill=skin, outline=outline)
            if direction == 0:  # Front face
                # Hair bangs
                draw.pieslice([cx - 7, hy - 2, cx + 7, hy + 10], 180, 360, fill=hair_col, outline=outline)
                draw.line([(cx - 4, hy), (cx + 3, hy)], fill=hair_hi)
                # Crisp pixel eyes
                draw.rectangle([cx - 3, hy + 5, cx - 2, hy + 7], fill=(28, 34, 48, 255))
                draw.rectangle([cx + 2, hy + 5, cx + 3, hy + 7], fill=(28, 34, 48, 255))
                draw.point((cx - 3, hy + 5), fill=(255, 255, 255, 255))
                draw.point((cx + 2, hy + 5), fill=(255, 255, 255, 255))
            elif direction == 1:  # Back of head
                draw.ellipse([cx - 7, hy - 2, cx + 7, hy + 11], fill=hair_col, outline=outline)
                draw.arc([cx - 5, hy, cx + 5, hy + 8], 200, 340, fill=hair_hi)
            else:
                flip = -1 if direction == 2 else 1
                draw.ellipse([cx - 7, hy - 2, cx + 7, hy + 10], fill=hair_col, outline=outline)
                # Side face cheek
                fx0 = cx + (1 if flip > 0 else -5)
                draw.rectangle([fx0, hy + 4, fx0 + 4, hy + 10], fill=skin)
                ex = cx + (3 if flip > 0 else -3)
                draw.rectangle([ex, hy + 5, ex + 1, hy + 7], fill=(28, 34, 48, 255))
                draw.line([(cx - 4, hy), (cx + 2, hy)], fill=hair_hi)

            # Traveler's pointed leaf-feather hat/hood accent
            draw.polygon([(cx - 6, hy + 1), (cx, hy - 4), (cx + 6, hy + 1)], fill=cloak_dark, outline=outline)
            draw.line([(cx - 3, hy - 1), (cx, hy - 3)], fill=cloak_hi)

    save_px(sheet, "traveler_sheet.png")


# ---------------------------------------------------------------------------
# 9. Soft Radial Glow Particle Texture (Fireflies / Bioluminescent Spores)
# ---------------------------------------------------------------------------
def gen_spore_particle():
    w, h = 32, 32
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    for y in range(h):
        for x in range(w):
            dx = (x - w * 0.5 + 0.5) / (w * 0.5)
            dy = (y - h * 0.5 + 0.5) / (h * 0.5)
            d = math.sqrt(dx * dx + dy * dy)
            a = max(0.0, 1.0 - d) ** 2.1
            core = clamp((1.0 - d * 2.2), 0.0, 1.0)
            val = int(clamp(200 + core * 55, 0, 255))
            px[x, y] = (val, val, val, int(a * 255))
    save_px(img, "particle_spore_glow.png")


# ---------------------------------------------------------------------------
# 10. Original Mystic Forest Exploration BGM (.wav, ~32s seamless loop)
# ---------------------------------------------------------------------------
def gen_mystic_forest_bgm():
    sr = 44100
    bpm = 75.0
    beat_sec = 60.0 / bpm
    total_beats = 40  # 32.0 seconds exact seamless loop
    dur = total_beats * beat_sec
    n_samples = int(sr * dur)
    t = np.linspace(0.0, dur, n_samples, endpoint=False, dtype=np.float64)

    left = np.zeros(n_samples, dtype=np.float64)
    right = np.zeros(n_samples, dtype=np.float64)

    def midi_to_hz(m):
        return 440.0 * (2.0 ** ((m - 69.0) / 12.0))

    # D Dorian / Ethereal Mystic Forest chord progression (8 beats per chord, 5 chords = 40 beats)
    # Dm9 -> Fmaj7#11 -> Cmaj9 -> Gm9 -> Am11 (loops softly back to Dm9)
    chords = [
        [50, 57, 62, 65, 69, 76],  # Dm9
        [53, 60, 64, 69, 71, 76],  # Fmaj7#11
        [48, 55, 62, 64, 67, 74],  # Cmaj9
        [43, 50, 58, 62, 65, 69],  # Gm9
        [45, 52, 57, 60, 67, 74],  # Am11
    ]

    # 1) Warm Ethereal Forest Pad (detuned sine/triangle shimmer with slow breathing LFO)
    chord_beats = 8
    for c_idx, notes in enumerate(chords):
        start_s = int(c_idx * chord_beats * beat_sec * sr)
        length_s = int((chord_beats + 1.5) * beat_sec * sr)
        lt = np.arange(length_s, dtype=np.float64) / sr
        # Smooth attack/release envelope
        env = np.minimum(lt / 1.4, 1.0) * np.minimum((length_s / sr - lt) / 1.8, 1.0)
        env = np.clip(env, 0.0, 1.0) ** 1.3
        lfo = 0.85 + 0.15 * np.sin(2.0 * math.pi * 0.22 * lt + c_idx)

        pad_l = np.zeros(length_s, dtype=np.float64)
        pad_r = np.zeros(length_s, dtype=np.float64)
        for ni, m in enumerate(notes[:5]):
            f = midi_to_hz(m)
            gain = 0.065 if ni == 0 else 0.036
            sig_l = np.sin(2.0 * math.pi * (f * 0.9985) * lt) + 0.25 * np.sin(2.0 * math.pi * f * 2.0 * lt)
            sig_r = np.sin(2.0 * math.pi * (f * 1.0015) * lt) + 0.25 * np.sin(2.0 * math.pi * f * 2.0 * lt)
            pad_l += sig_l * gain
            pad_r += sig_r * gain

        pad_l *= env * lfo
        pad_r *= env * lfo

        # Wrap seamlessly into loop buffer
        idxs = (start_s + np.arange(length_s)) % n_samples
        left[idxs] += pad_l
        right[idxs] += pad_r

    # 2) Delicate Mystic Harp / Celesta Arpeggios
    arp_pattern = [1, 2, 3, 5, 4, 3, 2, 4, 1, 3, 4, 5, 3, 2, 4, 5]
    for c_idx, notes in enumerate(chords):
        for step in range(16):  # eighth notes over 8 beats
            note_m = notes[arp_pattern[step] % len(notes)]
            if step % 4 == 3:
                note_m += 12  # sparkling upper harmonic
            f = midi_to_hz(note_m)
            start_s = int((c_idx * 8.0 + step * 0.5) * beat_sec * sr)
            note_dur = 2.6
            length_s = int(note_dur * sr)
            lt = np.arange(length_s, dtype=np.float64) / sr
            env = np.minimum(lt / 0.012, 1.0) * np.exp(-lt * 2.15)
            tone = (
                0.70 * np.sin(2.0 * math.pi * f * lt)
                + 0.22 * np.sin(2.0 * math.pi * f * 2.0 * lt) * np.exp(-lt * 3.5)
                + 0.08 * np.sin(2.0 * math.pi * f * 3.0 * lt) * np.exp(-lt * 5.0)
            ) * env * 0.095
            pan = 0.5 + 0.35 * math.sin(step * 0.8 + c_idx)
            idxs = (start_s + np.arange(length_s)) % n_samples
            left[idxs] += tone * (1.0 - pan * 0.5)
            right[idxs] += tone * (0.5 + pan * 0.5)

    # 3) Lonely Airy Wooden Flute Melody
    melody = [
        # (beat_start, dur_beats, midi_note)
        (2.0, 2.5, 74), (4.5, 1.5, 76), (6.0, 2.0, 77),
        (8.5, 3.0, 76), (12.0, 2.0, 72), (14.0, 2.0, 69),
        (17.0, 2.5, 74), (19.5, 1.5, 72), (21.0, 3.0, 71),
        (25.0, 2.5, 74), (27.5, 1.5, 77), (29.0, 3.0, 79),
        (33.0, 2.5, 76), (35.5, 1.5, 74), (37.0, 2.8, 72),
    ]
    for b_start, b_dur, midi in melody:
        f = midi_to_hz(midi)
        start_s = int(b_start * beat_sec * sr)
        length_s = int((b_dur + 0.6) * beat_sec * sr)
        lt = np.arange(length_s, dtype=np.float64) / sr
        env = np.minimum(lt / 0.18, 1.0) * np.minimum((length_s / sr - lt) / 0.45, 1.0)
        env = np.clip(env, 0.0, 1.0)
        vib = 1.0 + 0.0045 * np.sin(2.0 * math.pi * 5.2 * lt) * np.minimum(lt / 0.5, 1.0)
        phase = np.cumsum(2.0 * math.pi * f * vib / sr)
        flute = (0.78 * np.sin(phase) + 0.16 * np.sin(2.0 * phase) + 0.04 * np.sin(3.0 * phase)) * env * 0.09
        idxs = (start_s + np.arange(length_s)) % n_samples
        left[idxs] += flute * 0.85
        right[idxs] += flute * 0.95

    # 4) Subtle Filtered Woodland Breeze & Bioluminescent Chime Glints
    rng = np.random.default_rng(777)
    noise = rng.normal(0.0, 1.0, n_samples)
    # Soft 1-pole lowpass via FFT for smooth airy wind
    freqs = np.fft.rfftfreq(n_samples, 1.0 / sr)
    spec = np.fft.rfft(noise)
    band = np.exp(-((freqs - 520.0) / 260.0) ** 2)
    breeze = np.fft.irfft(spec * band, n=n_samples)
    breeze = breeze / (np.max(np.abs(breeze)) + 1e-9) * 0.018
    breeze_mod = 0.6 + 0.4 * np.sin(2.0 * math.pi * (t / dur) * 2.0)
    left += breeze * breeze_mod
    right += np.roll(breeze, 900) * breeze_mod

    # Gentle stereo delay reverb tail (circular for seamless loop)
    for d_ms, fb in [(240, 0.28), (410, 0.18), (620, 0.11)]:
        d_s = int(sr * d_ms / 1000.0)
        left_rev = np.roll(right, d_s) * fb
        right_rev = np.roll(left, d_s) * fb
        left += left_rev
        right += right_rev

    # Soft limiter & normalize to -3 dBFS
    peak = max(np.max(np.abs(left)), np.max(np.abs(right)), 1e-6)
    scale = 0.72 / peak
    left = np.tanh(left * scale * 1.15) * 0.82
    right = np.tanh(right * scale * 1.15) * 0.82

    interleaved = np.empty(n_samples * 2, dtype=np.int16)
    interleaved[0::2] = np.clip(left * 32767.0, -32767, 32767).astype(np.int16)
    interleaved[1::2] = np.clip(right * 32767.0, -32767, 32767).astype(np.int16)

    out_wav = AUDIO_DIR / "forest_mystic_bgm.wav"
    with wave.open(str(out_wav), "wb") as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        wf.writeframes(interleaved.tobytes())
    print(f"Saved {out_wav} ({dur:.1f}s stereo 44.1kHz)")


def main():
    gen_ground_forest_floor()
    gen_ground_moss_cobble()
    gen_bark_ancient_tree()
    gen_canopy_foliage()
    gen_mossy_stone()
    gen_altar_rune_stone()
    gen_wood_planks()
    gen_flora_cyan_mushrooms()
    gen_flora_emerald_fern()
    gen_flora_amber_blossom()
    gen_traveler_sheet()
    gen_spore_particle()
    gen_mystic_forest_bgm()


if __name__ == "__main__":
    main()
