#!/usr/bin/env python3
"""
Generate 100% original HD-2D pixel art sprites, environment textures (+ normal maps),
and synthesized original BGM/SFX audio for Amberbrook Town (Stage 1).
"""

import math
import os
import random
import struct
import wave
import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "godot_project", "assets"))
SPRITE_DIR = os.path.join(ROOT, "sprites")
TEX_DIR = os.path.join(ROOT, "textures")
NORM_DIR = os.path.join(ROOT, "textures", "normals")
BGM_DIR = os.path.join(ROOT, "audio", "bgm")
SFX_DIR = os.path.join(ROOT, "audio", "sfx")

for d in (SPRITE_DIR, TEX_DIR, NORM_DIR, BGM_DIR, SFX_DIR):
    os.makedirs(d, exist_ok=True)


def clamp(v, lo, hi):
    return max(lo, min(hi, v))


def generate_normal_map(height_grid: np.ndarray, strength: float = 2.6) -> Image.Image:
    """Create a seamless tangent-space normal map from a 2D height array [0, 1]."""
    h, w = height_grid.shape
    gx = (np.roll(height_grid, -1, axis=1) - np.roll(height_grid, 1, axis=1)) * strength
    gy = (np.roll(height_grid, -1, axis=0) - np.roll(height_grid, 1, axis=0)) * strength
    nx = -gx
    ny = -gy
    nz = np.ones_like(nx)
    length = np.sqrt(nx * nx + ny * ny + nz * nz)
    nx /= length
    ny /= length
    nz /= length
    rgb = np.zeros((h, w, 3), dtype=np.uint8)
    rgb[:, :, 0] = np.clip((nx * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
    rgb[:, :, 1] = np.clip((ny * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
    rgb[:, :, 2] = np.clip((nz * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
    return Image.fromarray(rgb, mode="RGB")


def save_tex(name: str, img: Image.Image, height: np.ndarray | None = None, norm_strength: float = 2.4):
    img.save(os.path.join(TEX_DIR, f"{name}.png"))
    if height is not None:
        nmap = generate_normal_map(height, norm_strength)
        nmap.save(os.path.join(NORM_DIR, f"{name}_normal.png"))


# =============================================================================
# 1. ORIGINAL PIXEL HERO SPRITE SHEET (48x48 per cell, 4 cols x 4 rows)
# Rows: 0=down, 1=up, 2=left, 3=right
# Cols: 0=idle_a, 1=walk_l, 2=idle_b, 3=walk_r
# Character: Original Dusk-Cloak Traveler "Rowan"
# =============================================================================
def draw_hero_frame(direction: str, frame_idx: int) -> Image.Image:
    W, H = 48, 48
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = img.load()

    # Cohesive warm-dusk traveler palette
    OUT = (28, 20, 24, 255)        # Crisp dark umber outline
    SKIN = (242, 201, 166, 255)
    SKIN_SH = (210, 158, 124, 255)
    HAIR_D = (74, 42, 32, 255)
    HAIR_M = (118, 68, 44, 255)
    HAIR_L = (164, 102, 62, 255)
    FEATH = (244, 224, 174, 255)   # Cream feather / ribbon accent
    CLOAK_D = (24, 58, 68, 255)    # Deep forest-teal cloak
    CLOAK_M = (38, 92, 102, 255)
    CLOAK_L = (64, 132, 138, 255)
    SCARF_D = (166, 74, 34, 255)   # Warm autumn amber-rust scarf
    SCARF_M = (218, 114, 46, 255)
    SCARF_L = (246, 166, 78, 255)
    TUNIC = (228, 214, 186, 255)
    TUNIC_SH = (182, 166, 138, 255)
    BELT = (86, 52, 32, 255)
    GOLD = (245, 204, 92, 255)
    PANTS = (58, 48, 56, 255)
    BOOT_D = (56, 34, 26, 255)
    BOOT_L = (98, 62, 42, 255)
    EYE = (32, 24, 32, 255)
    EYE_W = (250, 244, 232, 255)

    def put(x, y, c):
        ix, iy = int(round(x)), int(round(y))
        if 0 <= ix < W and 0 <= iy < H:
            px[ix, iy] = c

    def rect(x0, y0, x1, y1, c):
        for y in range(int(y0), int(y1) + 1):
            for x in range(int(x0), int(x1) + 1):
                put(x, y, c)

    def ellipse(cx, cy, rx, ry, c):
        for y in range(int(cy - ry - 1), int(cy + ry + 2)):
            for x in range(int(cx - rx - 1), int(cx + rx + 2)):
                dx = (x - cx) / max(rx, 0.1)
                dy = (y - cy) / max(ry, 0.1)
                if dx * dx + dy * dy <= 1.0:
                    put(x, y, c)

    # Stride & breathing bob
    bob = 0
    l_leg = 0
    r_leg = 0
    l_arm = 0
    r_arm = 0
    scarf_sway = 0
    if frame_idx == 0:
        bob = 0
    elif frame_idx == 1:
        bob = -1
        l_leg = -2
        r_leg = 2
        l_arm = 2
        r_arm = -2
        scarf_sway = 1
    elif frame_idx == 2:
        bob = 1  # Subtle idle breath / mid-stride settle
        scarf_sway = 0
    elif frame_idx == 3:
        bob = -1
        l_leg = 2
        r_leg = -2
        l_arm = -2
        r_arm = 2
        scarf_sway = -1

    cx = 24
    base_y = 44  # Feet rest around y=44 (leaving 3px margin at bottom)

    if direction in ("down", "up"):
        # --- LEGS & BOOTS ---
        ly_off = max(0, -l_leg)
        ry_off = max(0, -r_leg)
        # Left leg
        rect(cx - 5, base_y - 9 - ly_off, cx - 2, base_y - 4 - ly_off, PANTS)
        rect(cx - 5, base_y - 4 - ly_off, cx - 1, base_y - ly_off, BOOT_D)
        rect(cx - 4, base_y - 3 - ly_off, cx - 2, base_y - 1 - ly_off, BOOT_L)
        # Right leg
        rect(cx + 2, base_y - 9 - ry_off, cx + 5, base_y - 4 - ry_off, PANTS)
        rect(cx + 1, base_y - 4 - ry_off, cx + 5, base_y - ry_off, BOOT_D)
        rect(cx + 2, base_y - 3 - ry_off, cx + 4, base_y - 1 - ry_off, BOOT_L)

        # --- TORSO & TRAVELING CLOAK ---
        ty = base_y - 22 + bob
        # Back cloak tail
        if direction == "down":
            rect(cx - 8, ty + 4, cx + 8, base_y - 7 + bob, CLOAK_D)
            rect(cx - 7, ty + 3, cx + 7, base_y - 8 + bob, CLOAK_M)
            # Cream tunic center
            rect(cx - 4, ty + 4, cx + 4, base_y - 9 + bob, TUNIC)
            rect(cx - 4, ty + 10, cx + 4, base_y - 9 + bob, TUNIC_SH)
            # Cloak lapels open in front
            rect(cx - 7, ty + 2, cx - 4, base_y - 8 + bob, CLOAK_M)
            rect(cx + 4, ty + 2, cx + 7, base_y - 8 + bob, CLOAK_M)
            rect(cx - 6, ty + 2, cx - 5, base_y - 10 + bob, CLOAK_L)
            rect(cx + 5, ty + 2, cx + 6, base_y - 10 + bob, CLOAK_L)
            # Belt + golden buckle + cross strap
            rect(cx - 5, ty + 10, cx + 5, ty + 11, BELT)
            rect(cx - 1, ty + 10, cx + 1, ty + 11, GOLD)
            for k in range(7):
                put(cx - 4 + k, ty + 3 + k, BELT)
            # Arms swinging
            rect(cx - 9, ty + 4 + l_arm // 2, cx - 7, ty + 11 + l_arm // 2, CLOAK_D)
            rect(cx - 9, ty + 11 + l_arm // 2, cx - 7, ty + 13 + l_arm // 2, SKIN)
            rect(cx + 7, ty + 4 + r_arm // 2, cx + 9, ty + 11 + r_arm // 2, CLOAK_D)
            rect(cx + 7, ty + 11 + r_arm // 2, cx + 9, ty + 13 + r_arm // 2, SKIN)
        else:
            # Back view: full flowing teal traveler cloak + leather satchel + fluttering scarf tail
            rect(cx - 8, ty + 2, cx + 8, base_y - 7 + bob, CLOAK_D)
            rect(cx - 7, ty + 2, cx + 7, base_y - 8 + bob, CLOAK_M)
            # Cloak fold highlights
            rect(cx - 4, ty + 4, cx - 2, base_y - 9 + bob, CLOAK_L)
            rect(cx + 2, ty + 4, cx + 4, base_y - 9 + bob, CLOAK_L)
            # Leather pack on back
            rect(cx - 4, ty + 5, cx + 4, ty + 11, BOOT_D)
            rect(cx - 3, ty + 6, cx + 3, ty + 10, BOOT_L)
            rect(cx - 1, ty + 8, cx + 1, ty + 9, GOLD)
            # Arms
            rect(cx - 9, ty + 4 + l_arm // 2, cx - 8, ty + 12 + l_arm // 2, CLOAK_D)
            rect(cx + 8, ty + 4 + r_arm // 2, cx + 9, ty + 12 + r_arm // 2, CLOAK_D)

        # --- WARM AMBER SCARF ---
        rect(cx - 6, ty - 1, cx + 6, ty + 3, SCARF_D)
        rect(cx - 5, ty, cx + 5, ty + 2, SCARF_M)
        rect(cx - 3, ty, cx + 3, ty + 1, SCARF_L)
        if direction == "down":
            # Gold clasp at throat
            rect(cx - 1, ty + 2, cx + 1, ty + 3, GOLD)
            # Hanging scarf end
            rect(cx + 3 + scarf_sway, ty + 3, cx + 5 + scarf_sway, ty + 7, SCARF_M)
            put(cx + 4 + scarf_sway, ty + 7, SCARF_L)
        else:
            # Scarf tail flowing down back
            rect(cx + 1 + scarf_sway, ty + 3, cx + 4 + scarf_sway, ty + 8, SCARF_M)
            rect(cx + 2 + scarf_sway, ty + 3, cx + 3 + scarf_sway, ty + 6, SCARF_L)

        # --- HEAD & HAIR ---
        hy = ty - 9
        ellipse(cx, hy + 2, 6.2, 6.2, SKIN)
        if direction == "down":
            # Chin shadow
            rect(cx - 4, hy + 7, cx + 4, hy + 7, SKIN_SH)
            # Expressive RPG eyes
            rect(cx - 4, hy + 2, cx - 2, hy + 4, EYE)
            put(cx - 4, hy + 2, EYE_W)
            rect(cx + 2, hy + 2, cx + 4, hy + 4, EYE)
            put(cx + 2, hy + 2, EYE_W)
            # Subtle rosy cheek pixels
            put(cx - 5, hy + 5, SKIN_SH)
            put(cx + 5, hy + 5, SKIN_SH)
            # Chestnut hair crown + bangs
            ellipse(cx, hy - 2, 7.2, 4.8, HAIR_D)
            ellipse(cx, hy - 3, 6.2, 3.8, HAIR_M)
            rect(cx - 4, hy - 5, cx + 3, hy - 3, HAIR_L)
            # Side hair locks
            rect(cx - 7, hy - 2, cx - 6, hy + 4, HAIR_D)
            rect(cx + 6, hy - 2, cx + 7, hy + 4, HAIR_D)
            # Bangs framing forehead
            rect(cx - 5, hy - 1, cx - 3, hy + 1, HAIR_M)
            rect(cx - 1, hy - 2, cx + 2, hy, HAIR_M)
            rect(cx + 3, hy - 1, cx + 5, hy + 1, HAIR_M)
            # Small cream feather/accent on left temple
            rect(cx - 7, hy - 6, cx - 5, hy - 4, FEATH)
            put(cx - 8, hy - 7, FEATH)
        else:
            # Back of head covered in layered chestnut hair
            ellipse(cx, hy + 1, 7.0, 6.5, HAIR_D)
            ellipse(cx, hy, 6.0, 5.4, HAIR_M)
            rect(cx - 4, hy - 4, cx + 4, hy - 2, HAIR_L)
            rect(cx - 5, hy + 4, cx + 5, hy + 6, HAIR_D)
            # Feather accent visible at top-left
            rect(cx - 7, hy - 6, cx - 5, hy - 4, FEATH)
            put(cx - 8, hy - 7, FEATH)

    else:
        # SIDE PROFILE ("right", then mirror for "left")
        # Stride legs forward/back
        stride_f = l_leg * 2
        stride_b = r_leg * 2
        # Back leg
        rect(cx - 2 + stride_b, base_y - 9, cx + 1 + stride_b, base_y - 4, PANTS)
        rect(cx - 2 + stride_b, base_y - 4, cx + 3 + stride_b, base_y, BOOT_D)
        # Front leg
        rect(cx - 2 + stride_f, base_y - 9, cx + 2 + stride_f, base_y - 4, PANTS)
        rect(cx - 1 + stride_f, base_y - 4, cx + 4 + stride_f, base_y, BOOT_D)
        rect(cx + stride_f, base_y - 3, cx + 3 + stride_f, base_y - 1, BOOT_L)

        ty = base_y - 22 + bob
        # Flowing cloak behind
        rect(cx - 8, ty + 3, cx + 3, base_y - 8 + bob, CLOAK_D)
        rect(cx - 7, ty + 2, cx + 4, base_y - 9 + bob, CLOAK_M)
        rect(cx - 6, ty + 3, cx - 4, base_y - 10 + bob, CLOAK_L)
        # Front tunic edge
        rect(cx + 2, ty + 4, cx + 5, base_y - 9 + bob, TUNIC)
        rect(cx + 2, ty + 10, cx + 5, ty + 11, BELT)
        put(cx + 4, ty + 10, GOLD)
        # Leather pack on back
        rect(cx - 9, ty + 5, cx - 5, ty + 11, BOOT_D)
        rect(cx - 8, ty + 6, cx - 6, ty + 10, BOOT_L)
        # Swinging foreground arm
        ax = cx + (l_arm // 2)
        rect(ax - 1, ty + 4, ax + 2, ty + 11, CLOAK_L)
        rect(ax, ty + 11, ax + 2, ty + 13, SKIN)

        # Scarf + trailing tail behind
        rect(cx - 5, ty - 1, cx + 5, ty + 3, SCARF_D)
        rect(cx - 4, ty, cx + 5, ty + 2, SCARF_M)
        rect(cx - 2, ty, cx + 4, ty + 1, SCARF_L)
        rect(cx - 9 + scarf_sway, ty + 2, cx - 5, ty + 5, SCARF_M)
        rect(cx - 10 + scarf_sway, ty + 3, cx - 8 + scarf_sway, ty + 5, SCARF_L)

        # Side head
        hy = ty - 9
        ellipse(cx + 1, hy + 2, 5.6, 6.0, SKIN)
        # Eye facing right
        rect(cx + 3, hy + 2, cx + 5, hy + 4, EYE)
        put(cx + 4, hy + 2, EYE_W)
        put(cx + 5, hy + 5, SKIN_SH)
        # Hair covering back & top
        ellipse(cx - 1, hy - 2, 6.8, 5.0, HAIR_D)
        ellipse(cx - 1, hy - 3, 5.6, 4.0, HAIR_M)
        rect(cx - 4, hy - 5, cx + 3, hy - 3, HAIR_L)
        rect(cx - 7, hy - 1, cx - 2, hy + 6, HAIR_D)
        rect(cx - 6, hy, cx - 3, hy + 5, HAIR_M)
        # Feather accent
        rect(cx - 5, hy - 7, cx - 2, hy - 5, FEATH)
        put(cx - 6, hy - 8, FEATH)

        if direction == "left":
            img = img.transpose(Image.FLIP_LEFT_RIGHT)

    # Apply crisp 1px dark-umber pixel outline around all opaque pixels
    src = img.copy()
    spx = src.load()
    dpx = img.load()
    for y in range(1, H - 1):
        for x in range(1, W - 1):
            if spx[x, y][3] == 0:
                if (
                    spx[x - 1, y][3] > 0
                    or spx[x + 1, y][3] > 0
                    or spx[x, y - 1][3] > 0
                    or spx[x, y + 1][3] > 0
                ):
                    dpx[x, y] = OUT

    return img


def build_hero_sheet():
    sheet = Image.new("RGBA", (48 * 4, 48 * 4), (0, 0, 0, 0))
    dirs = ["down", "up", "left", "right"]
    for row, d in enumerate(dirs):
        for col in range(4):
            frame = draw_hero_frame(d, col)
            sheet.paste(frame, (col * 48, row * 48))
    sheet.save(os.path.join(SPRITE_DIR, "hero_traveler.png"))
    print("Generated hero_traveler.png (192x192)")


# =============================================================================
# 2. ORIGINAL SEAMLESS PIXEL TEXTURES + NORMAL MAPS
# =============================================================================
def build_cobblestone(name: str, palette: list[tuple[int, int, int]], mortar: tuple[int, int, int], seed: int, moss_chance: float = 0.0):
    rng = random.Random(seed)
    S = 128
    img = Image.new("RGB", (S, S), mortar)
    draw = ImageDraw.Draw(img)
    height = np.full((S, S), 0.15, dtype=np.float32)

    rows = 8
    row_h = S // rows
    for r in range(rows):
        y0 = r * row_h
        offset = (r % 2) * 10
        cols = 6
        col_w = S // cols
        for c in range(cols + 1):
            x0 = (c * col_w + offset) % S
            w = col_w - 3 + rng.randint(-1, 1)
            h = row_h - 3
            base = rng.choice(palette)
            hi = tuple(clamp(ch + 18, 0, 255) for ch in base)
            lo = tuple(clamp(ch - 22, 0, 255) for ch in base)
            for dy in range(1, h):
                for dx in range(1, w):
                    px_x = (x0 + dx) % S
                    px_y = (y0 + dy) % S
                    # Rounded stone corners
                    if (dx <= 1 or dx >= w - 1) and (dy <= 1 or dy >= h - 1):
                        continue
                    jitter = rng.randint(-6, 6)
                    if dy == 1 or dx == 1:
                        col = hi
                        hv = 0.85
                    elif dy == h - 1 or dx == w - 1:
                        col = lo
                        hv = 0.45
                    else:
                        col = tuple(clamp(ch + jitter, 0, 255) for ch in base)
                        hv = 0.72 + rng.uniform(-0.06, 0.08)
                    img.putpixel((px_x, px_y), col)
                    height[px_y, px_x] = hv
            if moss_chance > 0 and rng.random() < moss_chance:
                mx = (x0 + w) % S
                my = (y0 + rng.randint(1, h - 1)) % S
                img.putpixel((mx, my), (76, 98, 58))
                img.putpixel(((mx + 1) % S, my), (64, 84, 50))
    save_tex(name, img, height, norm_strength=2.8)


def build_grass_dusk():
    rng = random.Random(102)
    S = 128
    base_cols = [(58, 78, 48), (64, 86, 52), (52, 70, 44), (72, 92, 54)]
    img = Image.new("RGB", (S, S), (58, 78, 48))
    height = np.full((S, S), 0.45, dtype=np.float32)
    for y in range(S):
        for x in range(S):
            c = rng.choice(base_cols)
            n = rng.randint(-5, 5)
            img.putpixel((x, y), tuple(clamp(ch + n, 0, 255) for ch in c))
            height[y, x] = 0.42 + rng.uniform(-0.08, 0.08)
    # Pixel grass tufts & warm dusk clover specks
    for _ in range(280):
        x, y = rng.randrange(S), rng.randrange(S)
        tip = (92, 114, 62) if rng.random() > 0.14 else (142, 128, 68)
        sh = (42, 56, 36)
        img.putpixel((x, y), sh)
        img.putpixel((x, (y - 1) % S), tip)
        img.putpixel(((x + 1) % S, (y - 1) % S), (78, 100, 56))
        height[(y - 1) % S, x] = 0.72
    save_tex("tex_grass_dusk", img, height, norm_strength=1.8)


def build_wood_planks(name: str, base_rgb: tuple[int, int, int], seed: int, plank_rows: int = 6):
    rng = random.Random(seed)
    S = 128
    img = Image.new("RGB", (S, S), base_rgb)
    height = np.full((S, S), 0.65, dtype=np.float32)
    ph = S // plank_rows
    for r in range(plank_rows):
        y0 = r * ph
        shift = rng.randint(-12, 12)
        seam_x = rng.randrange(S)
        for dy in range(ph):
            y = y0 + dy
            for x in range(S):
                if dy == 0 or x == seam_x:
                    col = tuple(clamp(ch - 48, 0, 255) for ch in base_rgb)
                    hv = 0.15
                elif dy == 1:
                    col = tuple(clamp(ch + shift + 14, 0, 255) for ch in base_rgb)
                    hv = 0.80
                else:
                    grain = int(6 * math.sin((x + r * 17) * 0.18 + math.sin(dy * 0.45) * 2.0))
                    n = rng.randint(-4, 4)
                    col = tuple(clamp(ch + shift + grain + n, 0, 255) for ch in base_rgb)
                    hv = 0.62 + grain * 0.015
                img.putpixel((x, y), col)
                height[y, x] = hv
    save_tex(name, img, height, norm_strength=2.5)


def build_plaster_timber():
    rng = random.Random(205)
    S = 128
    plaster = (224, 206, 178)
    timber_d = (68, 44, 30)
    timber_m = (92, 60, 40)
    img = Image.new("RGB", (S, S), plaster)
    height = np.full((S, S), 0.48, dtype=np.float32)
    for y in range(S):
        for x in range(S):
            w = int(6 * math.sin(x * 0.09) * math.cos(y * 0.08))
            n = rng.randint(-5, 5)
            # Subtle warm stucco staining near bottom
            stain = int(max(0, (y - 90) * 0.35))
            c = (
                clamp(plaster[0] + w + n - stain, 0, 255),
                clamp(plaster[1] + w + n - stain, 0, 255),
                clamp(plaster[2] + w + n - int(stain * 1.1), 0, 255),
            )
            img.putpixel((x, y), c)
            height[y, x] = 0.46 + (w + n) * 0.008

    # Dark timber frame beams (border + center cross + subtle diagonals)
    def draw_beam(x0, y0, x1, y1):
        for y in range(y0, y1):
            for x in range(x0, x1):
                if 0 <= x < S and 0 <= y < S:
                    edge = (x == x0 or x == x1 - 1 or y == y0 or y == y1 - 1)
                    n = rng.randint(-5, 5)
                    b = timber_d if edge else timber_m
                    img.putpixel((x, y), tuple(clamp(ch + n, 0, 255) for ch in b))
                    height[y, x] = 0.88 if not edge else 0.72

    draw_beam(0, 0, S, 10)
    draw_beam(0, S - 10, S, S)
    draw_beam(0, 59, S, 69)
    draw_beam(0, 0, 10, S)
    draw_beam(S - 10, 0, S, S)
    draw_beam(59, 0, 69, S)
    save_tex("tex_plaster_timber", img, height, norm_strength=3.0)


def build_roof_shingles(name: str, palette: list[tuple[int, int, int]], seed: int):
    rng = random.Random(seed)
    S = 128
    img = Image.new("RGB", (S, S), palette[0])
    height = np.full((S, S), 0.3, dtype=np.float32)
    rows = 8
    rh = S // rows
    tw = 16
    for r in range(rows):
        y0 = r * rh
        off = (r % 2) * (tw // 2)
        for c in range(S // tw + 1):
            x0 = (c * tw + off) % S
            col = rng.choice(palette)
            hi = tuple(clamp(ch + 16, 0, 255) for ch in col)
            sh = tuple(clamp(ch - 32, 0, 255) for ch in col)
            for dy in range(rh):
                for dx in range(tw):
                    px_x = (x0 + dx) % S
                    px_y = (y0 + dy) % S
                    if dy == rh - 1 or dx == 0:
                        img.putpixel((px_x, px_y), sh)
                        height[px_y, px_x] = 0.2
                    elif dy == 0:
                        img.putpixel((px_x, px_y), hi)
                        height[px_y, px_x] = 0.85
                    else:
                        n = rng.randint(-5, 5)
                        img.putpixel((px_x, px_y), tuple(clamp(ch + n, 0, 255) for ch in col))
                        height[px_y, px_x] = 0.55 + (rh - dy) * 0.025
    save_tex(name, img, height, norm_strength=3.2)


def build_tavern_door():
    rng = random.Random(301)
    W, H = 96, 144
    img = Image.new("RGB", (W, H), (88, 52, 32))
    height = np.full((H, W), 0.5, dtype=np.float32)
    # Heavy vertical oak planks
    planks = 6
    pw = W // planks
    for p in range(planks):
        x0 = p * pw
        shift = rng.randint(-8, 8)
        for y in range(H):
            for dx in range(pw):
                x = x0 + dx
                if dx == 0:
                    c = (44, 26, 16)
                    hv = 0.18
                else:
                    g = int(5 * math.sin(y * 0.14 + p * 2.1))
                    c = (clamp(96 + shift + g, 0, 255), clamp(58 + shift + g, 0, 255), clamp(34 + shift + g, 0, 255))
                    hv = 0.62
                img.putpixel((x, y), c)
                height[y, x] = hv
    # Outer wood frame border
    draw = ImageDraw.Draw(img)
    for b in range(6):
        c = (54, 32, 20) if b < 2 else (74, 44, 26)
        draw.rectangle([b, b, W - 1 - b, H - 1 - b], outline=c)
    # Wrought-iron horizontal straps + rivets
    for sy in (28, 108):
        for y in range(sy, sy + 9):
            for x in range(6, W - 12):
                c = (38, 36, 40) if (y == sy or y == sy + 8) else (58, 56, 62)
                img.putpixel((x, y), c)
                height[y, x] = 0.88
        for rx in (16, 36, 56, 74):
            draw.ellipse([rx - 2, sy + 2, rx + 2, sy + 6], fill=(92, 88, 94))
    # Small warm glowing arched peep-window near upper center
    for y in range(44, 72):
        for x in range(30, 66):
            if y < 56:
                dx = (x - 48) / 18.0
                dy = (y - 56) / 12.0
                if dx * dx + dy * dy > 1.0:
                    continue
            if x in (30, 31, 47, 48, 64, 65) or y in (56, 57, 70, 71):
                img.putpixel((x, y), (46, 30, 22))
                height[y, x] = 0.78
            else:
                glow = 1.0 - min(1.0, abs(x - 48) / 28.0) * 0.25
                img.putpixel((x, y), (int(255 * glow), int(196 * glow), int(96 * glow)))
                height[y, x] = 0.30
    # Brass door ring handle on right side
    draw.ellipse([72, 74, 86, 88], outline=(232, 184, 78), width=3)
    draw.ellipse([76, 70, 82, 76], fill=(210, 158, 62))
    save_tex("tex_tavern_door", img, height, norm_strength=2.8)


def build_window_glow():
    W, H = 64, 80
    img = Image.new("RGB", (W, H), (54, 34, 22))
    for y in range(5, H - 5):
        for x in range(5, W - 5):
            # Warm golden hearth gradient (brighter amber at bottom-center)
            nx = (x - W / 2.0) / (W / 2.0)
            ny = (y - H * 0.62) / (H * 0.65)
            d = math.sqrt(nx * nx * 0.7 + ny * ny)
            t = clamp(1.0 - d * 0.65, 0.25, 1.0)
            r = int(clamp(255 * (0.85 + 0.15 * t), 0, 255))
            g = int(clamp(132 + 104 * t, 0, 255))
            b = int(clamp(44 + 86 * t * t, 0, 255))
            img.putpixel((x, y), (r, g, b))
    draw = ImageDraw.Draw(img)
    # Dark timber frame & mullions
    draw.rectangle([0, 0, W - 1, H - 1], outline=(42, 26, 18), width=5)
    draw.rectangle([W // 2 - 2, 0, W // 2 + 2, H - 1], fill=(46, 28, 18))
    draw.rectangle([0, H // 2 - 2, W - 1, H // 2 + 2], fill=(46, 28, 18))
    # Subtle warm glass lattice lines
    for lx in (W // 4, 3 * W // 4):
        draw.line([(lx, 5), (lx, H - 6)], fill=(120, 74, 36), width=1)
    for ly in (H // 4, 3 * H // 4):
        draw.line([(5, ly), (W - 6, ly)], fill=(120, 74, 36), width=1)
    save_tex("tex_window_glow", img)


def build_tavern_sign():
    W, H = 96, 64
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    # Carved wooden signboard
    draw.rounded_rectangle([4, 6, W - 5, H - 5], radius=8, fill=(76, 46, 28, 255), outline=(36, 22, 14, 255), width=3)
    draw.rounded_rectangle([9, 11, W - 10, H - 10], radius=5, fill=(58, 34, 22, 255), outline=(196, 148, 66, 255), width=2)
    # Foaming golden ale mug in center
    draw.rectangle([38, 24, 56, 48], fill=(218, 152, 54, 255), outline=(38, 24, 16, 255), width=2)
    draw.rectangle([42, 27, 46, 45], fill=(248, 206, 102, 255))
    # Mug handle
    draw.arc([52, 28, 64, 44], start=-90, end=90, fill=(218, 152, 54, 255), width=3)
    # Cream foam top
    for fx, fy, fr in [(41, 22, 5), (47, 20, 6), (53, 22, 5)]:
        draw.ellipse([fx - fr, fy - fr, fx + fr, fy + fr], fill=(252, 244, 220, 255))
    # Decorative golden wheat stalks flanking mug
    for side in (-1, 1):
        cx = 48 + side * 24
        draw.line([(cx, 48), (cx - side * 4, 20)], fill=(224, 178, 72, 255), width=2)
        for k in range(4):
            gy = 24 + k * 5
            gx = cx - side * (3 - k)
            draw.ellipse([gx - 3, gy - 2, gx + 3, gy + 2], fill=(244, 204, 96, 255))
    img.save(os.path.join(TEX_DIR, "tex_tavern_sign.png"))


def build_foliage_cluster(name: str, colors: list[tuple[int, int, int]], seed: int):
    rng = random.Random(seed)
    S = 64
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    # Organic overlapping pixel leaf puffs
    for _ in range(42):
        angle = rng.uniform(0, math.tau)
        dist = rng.uniform(0, 18.0)
        cx = int(S / 2 + math.cos(angle) * dist)
        cy = int(S / 2 + math.sin(angle) * dist)
        r = rng.randint(5, 11)
        # Lighter leaves near top-left, darker near bottom
        if cy < S * 0.44:
            col = colors[2]
        elif cy < S * 0.62:
            col = colors[1]
        else:
            col = colors[0]
        draw.ellipse([cx - r, cy - r, cx + r, cy + r], fill=col + (255,))
    # Crisp dark outline
    src = img.copy()
    spx = src.load()
    dpx = img.load()
    outline = tuple(clamp(ch - 38, 0, 255) for ch in colors[0]) + (255,)
    for y in range(1, S - 1):
        for x in range(1, S - 1):
            if spx[x, y][3] == 0:
                if (
                    spx[x - 1, y][3] > 0
                    or spx[x + 1, y][3] > 0
                    or spx[x, y - 1][3] > 0
                    or spx[x, y + 1][3] > 0
                ):
                    dpx[x, y] = outline
    img.save(os.path.join(TEX_DIR, f"{name}.png"))


def build_water_pattern():
    S = 128
    height = np.zeros((S, S), dtype=np.float32)
    img = Image.new("RGB", (S, S))
    for y in range(S):
        for x in range(S):
            u = x / S * math.tau
            v = y / S * math.tau
            w = (
                0.35 * math.sin(u * 2.0 + v * 3.0)
                + 0.25 * math.cos(u * 4.0 - v * 2.0)
                + 0.20 * math.sin(u * 6.0 + v * 5.0)
                + 0.20 * math.cos(u * 3.0 + v * 7.0)
            )
            h = 0.5 + 0.45 * w
            height[y, x] = h
            r = int(clamp(32 + 28 * h, 0, 255))
            g = int(clamp(82 + 46 * h, 0, 255))
            b = int(clamp(108 + 48 * h, 0, 255))
            img.putpixel((x, y), (r, g, b))
    save_tex("tex_water_pattern", img, height, norm_strength=2.2)


def build_woven_rug():
    W, H = 128, 96
    img = Image.new("RGB", (W, H), (118, 34, 34))
    draw = ImageDraw.Draw(img)
    draw.rectangle([4, 4, W - 5, H - 5], outline=(218, 174, 78), width=4)
    draw.rectangle([12, 12, W - 13, H - 13], outline=(168, 72, 46), width=3)
    draw.rectangle([18, 18, W - 19, H - 19], fill=(98, 28, 32), outline=(218, 174, 78), width=2)
    # Diamond center motif
    cx, cy = W // 2, H // 2
    draw.polygon([(cx, 24), (W - 26, cy), (cx, H - 25), (26, cy)], fill=(138, 46, 38), outline=(228, 186, 92))
    draw.polygon([(cx, 34), (W - 40, cy), (cx, H - 35), (40, cy)], fill=(182, 126, 48), outline=(246, 214, 124))
    # Woven pixel texture noise
    rng = random.Random(404)
    for y in range(H):
        for x in range(W):
            c = img.getpixel((x, y))
            n = rng.randint(-6, 6) + (3 if (x + y) % 2 == 0 else -3)
            img.putpixel((x, y), tuple(clamp(ch + n, 0, 255) for ch in c))
    save_tex("tex_woven_rug", img)


# =============================================================================
# 3. 100% ORIGINAL SYNTHESIZED AUDIO (BGM & SFX)
# =============================================================================
def write_wav_stereo(path: str, left: np.ndarray, right: np.ndarray, sr: int = 22050):
    peak = max(float(np.max(np.abs(left))), float(np.max(np.abs(right))), 1e-6)
    scale = 0.82 / peak if peak > 0.82 else 1.0
    l_i16 = np.clip(left * scale * 32767.0, -32768, 32767).astype(np.int16)
    r_i16 = np.clip(right * scale * 32767.0, -32768, 32767).astype(np.int16)
    interleaved = np.empty(l_i16.size * 2, dtype=np.int16)
    interleaved[0::2] = l_i16
    interleaved[1::2] = r_i16
    with wave.open(path, "wb") as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        wf.writeframes(interleaved.tobytes())


def write_wav_mono(path: str, data: np.ndarray, sr: int = 22050):
    peak = max(float(np.max(np.abs(data))), 1e-6)
    scale = 0.88 / peak if peak > 0.88 else 1.0
    pcm = np.clip(data * scale * 32767.0, -32768, 32767).astype(np.int16)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        wf.writeframes(pcm.tobytes())


def midi_to_hz(note: int) -> float:
    return 440.0 * (2.0 ** ((note - 69) / 12.0))


def synth_pluck(freq: float, dur: float, sr: int, amp: float = 0.35) -> np.ndarray:
    n = int(dur * sr)
    t = np.arange(n, dtype=np.float32) / sr
    env = np.exp(-t * 4.5) * np.minimum(1.0, t / 0.008)
    sig = (
        0.65 * np.sin(2.0 * math.pi * freq * t)
        + 0.25 * np.sin(2.0 * math.pi * freq * 2.0 * t) * np.exp(-t * 3.0)
        + 0.10 * np.sin(2.0 * math.pi * freq * 3.0 * t) * np.exp(-t * 6.0)
    )
    return sig * env * amp


def synth_flute(freq: float, dur: float, sr: int, amp: float = 0.26) -> np.ndarray:
    n = int(dur * sr)
    t = np.arange(n, dtype=np.float32) / sr
    attack = np.minimum(1.0, t / 0.065)
    release = np.minimum(1.0, (dur - t) / 0.09)
    env = attack * np.maximum(0.0, release)
    vib = 1.0 + 0.0045 * np.sin(2.0 * math.pi * 5.2 * t)
    phase = 2.0 * math.pi * freq * np.cumsum(vib) / sr
    sig = 0.80 * np.sin(phase) + 0.16 * np.sin(phase * 2.0) + 0.04 * np.sin(phase * 3.0)
    return sig * env * amp


def synth_pad(freq: float, dur: float, sr: int, amp: float = 0.16) -> np.ndarray:
    n = int(dur * sr)
    t = np.arange(n, dtype=np.float32) / sr
    attack = np.minimum(1.0, t / 0.18)
    release = np.minimum(1.0, (dur - t) / 0.22)
    env = attack * np.maximum(0.0, release)
    sig = (
        0.6 * np.sin(2.0 * math.pi * freq * t)
        + 0.28 * np.sin(2.0 * math.pi * freq * 2.0 * t)
        + 0.12 * np.sin(2.0 * math.pi * freq * 0.5 * t)
    )
    return sig * env * amp


def add_note(buf: np.ndarray, note_sig: np.ndarray, start_idx: int):
    end_idx = min(len(buf), start_idx + len(note_sig))
    if start_idx < len(buf) and end_idx > start_idx:
        buf[start_idx:end_idx] += note_sig[: end_idx - start_idx]


def build_town_bgm():
    """Original 8-bar pastoral dusk town theme in D Major (3/4 gentle waltz)."""
    sr = 22050
    bpm = 96.0
    beat = 60.0 / bpm
    total_beats = 24  # 8 bars of 3/4
    total_samples = int(total_beats * beat * sr)
    left = np.zeros(total_samples, dtype=np.float32)
    right = np.zeros(total_samples, dtype=np.float32)

    # Chord progression (D - A/C# - Bm - F#m - G - D/F# - Em7 - A7)
    chords = [
        (50, [62, 66, 69]),
        (49, [61, 64, 69]),
        (47, [59, 62, 66]),
        (42, [57, 61, 66]),
        (43, [59, 62, 67]),
        (42, [57, 62, 66]),
        (40, [59, 62, 64]),
        (45, [57, 61, 64]),
    ]

    for bar, (bass, triad) in enumerate(chords):
        bar_start = bar * 3.0 * beat
        # Warm cello/pad bass
        pad = synth_pad(midi_to_hz(bass), 3.0 * beat, sr, 0.20)
        idx = int(bar_start * sr)
        add_note(left, pad, idx)
        add_note(right, pad, idx)
        # Harp/lute arpeggio in 8th notes
        arp = [bass + 12, triad[0], triad[1], triad[2], triad[1], triad[0]]
        for step, m in enumerate(arp):
            st = int((bar_start + step * 0.5 * beat) * sr)
            pl = synth_pluck(midi_to_hz(m), 1.15 * beat, sr, 0.20)
            pan = 0.35 if step % 2 == 0 else 0.65
            add_note(left, pl * (1.0 - pan * 0.3), st)
            add_note(right, pl * (0.7 + pan * 0.3), st)

    # Original wistful dusk flute melody
    melody = [
        (0.0, 74, 1.5), (1.5, 76, 0.5), (2.0, 78, 1.0),
        (3.0, 76, 1.5), (4.5, 73, 0.5), (5.0, 69, 1.0),
        (6.0, 71, 1.5), (7.5, 74, 0.5), (8.0, 73, 1.0),
        (9.0, 69, 2.5),
        (12.0, 71, 1.0), (13.0, 74, 1.0), (14.0, 79, 1.0),
        (15.0, 78, 1.5), (16.5, 76, 0.5), (17.0, 74, 1.0),
        (18.0, 76, 1.5), (19.5, 74, 0.5), (20.0, 71, 1.0),
        (21.0, 73, 2.5),
    ]
    for b_pos, note, b_dur in melody:
        st = int(b_pos * beat * sr)
        fl = synth_flute(midi_to_hz(note), b_dur * beat, sr, 0.24)
        add_note(left, fl * 0.92, st)
        add_note(right, fl * 1.0, st)

    # Subtle gentle tail reverb (simple comb delay)
    delay = int(0.19 * sr)
    left[delay:] += right[:-delay] * 0.22
    right[delay:] += left[:-delay] * 0.22

    # Tiny fade at loop boundaries for click-free seamless looping
    fade = int(0.02 * sr)
    ramp = np.linspace(0.0, 1.0, fade, dtype=np.float32)
    left[:fade] *= ramp
    right[:fade] *= ramp
    left[-fade:] *= ramp[::-1]
    right[-fade:] *= ramp[::-1]

    write_wav_stereo(os.path.join(BGM_DIR, "bgm_amberbrook_town.wav"), left, right, sr)
    print("Generated bgm_amberbrook_town.wav")


def build_tavern_bgm():
    """Original 8-bar cozy hearth tavern acoustic ballad in G Major."""
    sr = 22050
    bpm = 108.0
    beat = 60.0 / bpm
    total_beats = 24
    total_samples = int(total_beats * beat * sr)
    left = np.zeros(total_samples, dtype=np.float32)
    right = np.zeros(total_samples, dtype=np.float32)

    chords = [
        (43, [55, 59, 62]),
        (48, [60, 64, 67]),
        (45, [57, 60, 64]),
        (50, [57, 62, 66]),
        (47, [59, 62, 66]),
        (40, [55, 59, 64]),
        (48, [55, 60, 64]),
        (50, [57, 62, 66]),
    ]
    for bar, (bass, triad) in enumerate(chords):
        bs = bar * 3.0 * beat
        # Warm guitar boom-chuck-chuck
        p0 = synth_pluck(midi_to_hz(bass), 1.4 * beat, sr, 0.30)
        add_note(left, p0, int(bs * sr))
        add_note(right, p0, int(bs * sr))
        for b in (1.0, 2.0):
            for k, m in enumerate(triad):
                st = int((bs + (b + k * 0.04) * beat) * sr)
                pl = synth_pluck(midi_to_hz(m), 0.75 * beat, sr, 0.16)
                add_note(left, pl * 0.9, st)
                add_note(right, pl * 1.0, st)

    melody = [
        (0.0, 67, 1.0), (1.0, 71, 1.0), (2.0, 74, 1.0),
        (3.0, 72, 1.5), (4.5, 71, 0.5), (5.0, 67, 1.0),
        (6.0, 69, 1.5), (7.5, 71, 0.5), (8.0, 72, 1.0),
        (9.0, 69, 2.5),
        (12.0, 71, 1.0), (13.0, 74, 1.0), (14.0, 76, 1.0),
        (15.0, 74, 1.5), (16.5, 71, 0.5), (17.0, 67, 1.0),
        (18.0, 69, 1.0), (19.0, 67, 1.0), (20.0, 64, 1.0),
        (21.0, 66, 2.5),
    ]
    for b_pos, note, b_dur in melody:
        st = int(b_pos * beat * sr)
        fl = synth_flute(midi_to_hz(note), b_dur * beat, sr, 0.20)
        add_note(left, fl, st)
        add_note(right, fl * 0.92, st)

    fade = int(0.02 * sr)
    ramp = np.linspace(0.0, 1.0, fade, dtype=np.float32)
    left[:fade] *= ramp
    right[:fade] *= ramp
    left[-fade:] *= ramp[::-1]
    right[-fade:] *= ramp[::-1]
    write_wav_stereo(os.path.join(BGM_DIR, "bgm_tavern_hearth.wav"), left, right, sr)
    print("Generated bgm_tavern_hearth.wav")


def build_sfx():
    sr = 22050
    rng = np.random.default_rng(77)

    # 1. Door push open: brass latch click + warm wooden hinge creak + soft resonant thud
    dur = 0.42
    n = int(dur * sr)
    t = np.arange(n, dtype=np.float32) / sr
    # Latch click at 0.01s
    latch = np.exp(-np.maximum(0.0, t - 0.01) * 90.0) * (t >= 0.01) * (
        0.5 * np.sin(2.0 * math.pi * 1240.0 * t) + 0.4 * rng.standard_normal(n)
    )
    # Wood creak glide 0.06s..0.34s
    creak_env = np.exp(-((t - 0.19) ** 2) / (2 * 0.065 ** 2))
    creak_freq = 210.0 + 75.0 * np.sin(2.0 * math.pi * 3.8 * t)
    creak_phase = 2.0 * math.pi * np.cumsum(creak_freq) / sr
    creak = creak_env * (0.35 * np.sin(creak_phase) + 0.22 * np.sin(creak_phase * 2.1) + 0.12 * np.sin(creak_phase * 3.3))
    # Soft oak body thud
    thud = np.exp(-t * 18.0) * 0.35 * np.sin(2.0 * math.pi * 105.0 * t)
    write_wav_mono(os.path.join(SFX_DIR, "sfx_door_push.wav"), latch * 0.45 + creak * 0.55 + thud * 0.5, sr)

    # 2. Cobblestone footstep
    n2 = int(0.11 * sr)
    t2 = np.arange(n2, dtype=np.float32) / sr
    noise = rng.standard_normal(n2).astype(np.float32)
    step_stone = np.exp(-t2 * 48.0) * (0.45 * np.sin(2.0 * math.pi * 320.0 * t2) + 0.55 * noise)
    write_wav_mono(os.path.join(SFX_DIR, "sfx_step_stone.wav"), step_stone * 0.42, sr)

    # 3. Wood floor footstep
    n3 = int(0.12 * sr)
    t3 = np.arange(n3, dtype=np.float32) / sr
    noise3 = rng.standard_normal(n3).astype(np.float32)
    step_wood = np.exp(-t3 * 36.0) * (0.62 * np.sin(2.0 * math.pi * 165.0 * t3) + 0.38 * noise3 * np.exp(-t3 * 25.0))
    write_wav_mono(os.path.join(SFX_DIR, "sfx_step_wood.wav"), step_wood * 0.48, sr)
    print("Generated SFX wav files")


def main():
    build_hero_sheet()

    # Textures + Normal Maps
    build_cobblestone(
        "tex_cobblestone",
        [(138, 128, 114), (126, 116, 104), (150, 138, 120), (118, 112, 104)],
        (68, 62, 56),
        seed=11,
        moss_chance=0.22,
    )
    build_cobblestone(
        "tex_plaza_stone",
        [(154, 144, 128), (144, 134, 118), (164, 152, 134), (136, 128, 116)],
        (82, 74, 64),
        seed=19,
        moss_chance=0.08,
    )
    build_cobblestone(
        "tex_stone_wall",
        [(122, 114, 106), (110, 104, 98), (134, 124, 114), (100, 96, 92)],
        (54, 48, 44),
        seed=23,
        moss_chance=0.18,
    )
    build_grass_dusk()
    build_wood_planks("tex_wood_planks", (134, 92, 58), seed=31, plank_rows=6)
    build_wood_planks("tex_dark_timber", (74, 48, 34), seed=37, plank_rows=4)
    build_plaster_timber()
    build_roof_shingles(
        "tex_roof_terracotta",
        [(152, 68, 48), (138, 58, 42), (166, 78, 54), (126, 54, 40)],
        seed=41,
    )
    build_roof_shingles(
        "tex_roof_slate",
        [(74, 84, 98), (66, 74, 88), (84, 94, 108), (58, 66, 80)],
        seed=47,
    )
    build_tavern_door()
    build_window_glow()
    build_tavern_sign()
    build_foliage_cluster("tex_foliage_green", [(36, 66, 42), (56, 98, 54), (92, 136, 68)], seed=51)
    build_foliage_cluster("tex_foliage_autumn", [(124, 62, 32), (178, 98, 38), (224, 148, 58)], seed=59)
    build_water_pattern()
    build_woven_rug()

    # Audio
    build_town_bgm()
    build_tavern_bgm()
    build_sfx()
    print("ALL ORIGINAL ASSETS GENERATED SUCCESSFULLY.")


if __name__ == "__main__":
    main()
