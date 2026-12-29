"""Generate 100% original HD-2D pixel-art sprite sheets, environment textures, and UI icons."""
import math
import os
import random
from PIL import Image, ImageDraw

SPRITE_DIR = os.path.join("modules", "battle", "assets", "sprites")
TEX_DIR = os.path.join("modules", "battle", "assets", "textures")
ICON_DIR = os.path.join("modules", "battle", "assets", "icons")
for d in (SPRITE_DIR, TEX_DIR, ICON_DIR):
    os.makedirs(d, exist_ok=True)


# ---------------------------------------------------------------------------
# Low-level crisp pixel drawing helpers (nearest-neighbor, zero antialiasing)
# ---------------------------------------------------------------------------
def px(img: Image.Image, x: int, y: int, col):
    w, h = img.size
    if 0 <= x < w and 0 <= y < h:
        if len(col) == 4 and col[3] < 255:
            bg = img.getpixel((x, y))
            a = col[3] / 255.0
            na = a + bg[3] / 255.0 * (1.0 - a)
            if na <= 0:
                return
            r = int((col[0] * a + bg[0] * bg[3] / 255.0 * (1.0 - a)) / na)
            g = int((col[1] * a + bg[1] * bg[3] / 255.0 * (1.0 - a)) / na)
            b = int((col[2] * a + bg[2] * bg[3] / 255.0 * (1.0 - a)) / na)
            img.putpixel((x, y), (r, g, b, int(na * 255)))
        else:
            c = col if len(col) == 4 else (col[0], col[1], col[2], 255)
            img.putpixel((x, y), c)


def rect(img, x0, y0, x1, y1, col):
    for y in range(int(round(y0)), int(round(y1)) + 1):
        for x in range(int(round(x0)), int(round(x1)) + 1):
            px(img, x, y, col)


def ellipse(img, cx, cy, rx, ry, col):
    if rx <= 0 or ry <= 0:
        return
    for y in range(int(cy - ry - 1), int(cy + ry + 2)):
        for x in range(int(cx - rx - 1), int(cx + rx + 2)):
            dx = (x - cx) / rx
            dy = (y - cy) / ry
            if dx * dx + dy * dy <= 1.0:
                px(img, x, y, col)


def line(img, x0, y0, x1, y1, col, thickness=1):
    x0, y0, x1, y1 = int(round(x0)), int(round(y0)), int(round(x1)), int(round(y1))
    steps = max(abs(x1 - x0), abs(y1 - y0), 1)
    r = thickness // 2
    for i in range(steps + 1):
        t = i / steps
        x = int(round(x0 + (x1 - x0) * t))
        y = int(round(y0 + (y1 - y0) * t))
        for oy in range(-r, r + 1):
            for ox in range(-r, r + 1):
                if ox * ox + oy * oy <= r * r + 0.5:
                    px(img, x + ox, y + oy, col)


def add_pixel_outline(img: Image.Image, outline_col=(20, 18, 30, 255)):
    """Add crisp 1px dark outline around opaque pixels."""
    w, h = img.size
    src = img.copy()
    pix = src.load()
    out = img.load()
    for y in range(h):
        for x in range(w):
            if pix[x, y][3] == 0:
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and pix[nx, ny][3] >= 180:
                        out[x, y] = outline_col
                        break


# ---------------------------------------------------------------------------
# 1. ORIGINAL HERO SPRITE SHEET (64x64 per frame, 6 rows x 6 cols)
#    Warm crimson-terracotta traveler's cloak, navy tunic, windswept hair,
#    gleaming gold-hilted runed broadsword. Facing right.
# ---------------------------------------------------------------------------
HERO_PAL = {
    "outline": (24, 18, 32, 255),
    "cloak_hi": (218, 86, 72, 255),
    "cloak_mid": (176, 52, 54, 255),
    "cloak_sh": (118, 30, 42, 255),
    "cloak_dk": (74, 20, 32, 255),
    "scarf": (242, 198, 108, 255),
    "scarf_sh": (184, 134, 58, 255),
    "tunic_hi": (72, 92, 128, 255),
    "tunic_mid": (46, 62, 94, 255),
    "tunic_sh": (28, 38, 62, 255),
    "leather": (122, 78, 52, 255),
    "leather_sh": (78, 46, 32, 255),
    "skin_hi": (252, 224, 198, 255),
    "skin_mid": (236, 194, 162, 255),
    "skin_sh": (196, 146, 118, 255),
    "hair_hi": (146, 98, 64, 255),
    "hair_mid": (102, 64, 44, 255),
    "hair_sh": (64, 38, 28, 255),
    "eye": (36, 52, 74, 255),
    "blade_hi": (246, 252, 255, 255),
    "blade_mid": (184, 206, 228, 255),
    "blade_sh": (112, 134, 164, 255),
    "gold_hi": (255, 230, 128, 255),
    "gold_mid": (218, 172, 70, 255),
    "gold_sh": (146, 104, 36, 255),
    "boot": (68, 46, 40, 255),
    "boot_hi": (106, 74, 62, 255),
}


def draw_hero_frame(state: str, f: int) -> Image.Image:
    im = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    P = HERO_PAL
    # Base anchor: feet around y=56, center x=28
    cx, cy = 28, 56
    bob = 0
    lean = 0
    cloak_sway = int(round(math.sin(f * math.pi / 3.0) * 2.0))
    sword_mode = "ready"
    slash_phase = 0
    cast_glow = 0.0

    if state == "idle":
        bob = -1 if f in (1, 2, 3) else 0
    elif state == "attack":
        # 0: windup, 1: dash, 2: slash peak, 3: slash follow, 4: hold, 5: recover
        offsets = [(-4, 0, "windup", 0), (3, -1, "windup", 0), (6, -1, "slash", 1), (5, 0, "slash", 2), (3, 0, "follow", 0), (1, 0, "ready", 0)]
        dx, bob, sword_mode, slash_phase = offsets[f % 6]
        cx += dx
    elif state == "cast":
        bob = -1 if f % 2 == 1 else 0
        sword_mode = "cast"
        cast_glow = 0.4 + 0.6 * math.sin(f * math.pi / 5.0)
        cloak_sway = -3 - (f % 2)
    elif state == "defend":
        bob = 2
        cx -= 2
        sword_mode = "defend"
        cloak_sway = -1
    elif state == "hurt":
        dx = [-5, -7, -4, -2][f % 4]
        cx += dx
        bob = -1 if f < 2 else 0
        lean = -2
        sword_mode = "hurt"
        cloak_sway = -4
    elif state == "victory":
        bob = -2 if f in (1, 2) else (-1 if f == 3 else 0)
        sword_mode = "victory"
        cloak_sway = 2 + (f % 2)

    # Subtle ground shadow ellipse
    ellipse(im, cx, 57, 10, 3, (12, 16, 26, 95))

    # 1. Flowing back cape (warm crimson-terracotta)
    for row in range(22):
        y = cy - 28 + bob + row
        w_left = 7 + int(row * 0.45) + max(0, -cloak_sway)
        sway_x = int(cloak_sway * (row / 22.0))
        x0 = cx - w_left + sway_x + lean
        x1 = cx + 2 + lean
        for x in range(x0, x1 + 1):
            if x == x0 or row > 19:
                col = P["cloak_dk"]
            elif x < x0 + 3:
                col = P["cloak_sh"]
            elif x > x1 - 4 and row < 14:
                col = P["cloak_hi"]
            else:
                col = P["cloak_mid"]
            px(im, x, y, col)
    # Cloak gold trim hem
    for x in range(cx - 14 + cloak_sway + lean, cx + 1 + lean):
        if (x + f) % 2 == 0:
            px(im, x, cy - 8 + bob, P["gold_mid"])

    # 2. Legs & boots (athletic battle stance)
    stride = 3 if state != "attack" else (5 if f in (1, 2, 3) else 3)
    # Back leg
    rect(im, cx - stride - 2, cy - 12 + bob, cx - stride + 1, cy - 4, P["tunic_sh"])
    rect(im, cx - stride - 3, cy - 5, cx - stride + 2, cy - 1, P["boot"])
    rect(im, cx - stride - 2, cy - 5, cx - stride, cy - 4, P["boot_hi"])
    # Front leg
    rect(im, cx + stride - 1, cy - 12 + bob, cx + stride + 2, cy - 4, P["tunic_mid"])
    rect(im, cx + stride - 1, cy - 5, cx + stride + 4, cy - 1, P["boot"])
    rect(im, cx + stride, cy - 5, cx + stride + 2, cy - 4, P["boot_hi"])

    # 3. Torso (navy traveler tunic + leather belt + shoulder cloak drape)
    ty = cy - 26 + bob
    rect(im, cx - 4 + lean, ty, cx + 5 + lean, ty + 14, P["tunic_mid"])
    rect(im, cx - 4 + lean, ty, cx - 2 + lean, ty + 14, P["tunic_sh"])
    rect(im, cx + 2 + lean, ty + 1, cx + 4 + lean, ty + 10, P["tunic_hi"])
    # Belt & gold buckle
    rect(im, cx - 4 + lean, ty + 10, cx + 5 + lean, ty + 12, P["leather"])
    rect(im, cx + 1 + lean, ty + 10, cx + 3 + lean, ty + 12, P["gold_hi"])
    # Shoulder mantle & gold clasp
    rect(im, cx - 6 + lean, ty - 1, cx + 6 + lean, ty + 4, P["cloak_mid"])
    rect(im, cx - 5 + lean, ty - 1, cx + 4 + lean, ty + 1, P["cloak_hi"])
    rect(im, cx - 3 + lean, ty + 3, cx + 5 + lean, ty + 5, P["scarf"])
    rect(im, cx + 2 + lean, ty + 2, cx + 4 + lean, ty + 4, P["gold_hi"])
    # Trailing scarf tail
    line(im, cx - 5 + lean, ty + 3, cx - 11 + cloak_sway, ty + 8 + abs(cloak_sway // 2), P["scarf"], 1)
    line(im, cx - 5 + lean, ty + 4, cx - 10 + cloak_sway, ty + 9 + abs(cloak_sway // 2), P["scarf_sh"], 1)

    # 4. Head & windswept hair
    hx = cx + 1 + lean
    hy = ty - 9
    # Face
    ellipse(im, hx, hy + 2, 5, 5, P["skin_mid"])
    rect(im, hx - 1, hy - 1, hx + 4, hy + 4, P["skin_hi"])
    rect(im, hx - 4, hy + 3, hx - 2, hy + 6, P["skin_sh"])
    # Determined eye (facing right)
    rect(im, hx + 2, hy + 1, hx + 3, hy + 2, P["eye"])
    px(im, hx + 2, hy + 1, (240, 248, 255, 255))
    # Hair volume + windswept bangs & back spikes
    ellipse(im, hx - 1, hy - 2, 6, 4, P["hair_mid"])
    rect(im, hx - 5, hy - 4, hx + 4, hy - 1, P["hair_hi"])
    rect(im, hx - 7, hy - 2, hx - 3, hy + 3, P["hair_sh"])
    # Bangs & back spikes
    line(im, hx - 6, hy - 1, hx - 9 + cloak_sway // 2, hy + 1, P["hair_mid"], 1)
    line(im, hx - 6, hy - 3, hx - 8, hy - 4, P["hair_hi"], 1)
    px(im, hx + 4, hy - 2, P["hair_hi"])
    px(im, hx + 5, hy - 1, P["hair_mid"])
    # Traveler headband
    rect(im, hx - 5, hy - 2, hx + 4, hy - 2, P["scarf"])

    # 5. Sword arm & Gleaming Runed Broadsword
    sx = cx + 5 + lean
    sy = ty + 5
    if sword_mode == "ready":
        # Arm holding sword diagonally forward-up
        rect(im, sx - 1, sy - 1, sx + 3, sy + 2, P["leather"])
        # Hilt
        line(im, sx + 2, sy + 1, sx + 5, sy - 2, P["gold_mid"], 1)
        line(im, sx + 3, sy - 3, sx + 7, sy + 1, P["gold_hi"], 1)
        # Blade pointing up-right
        line(im, sx + 5, sy - 2, sx + 18, sy - 15, P["blade_mid"], 2)
        line(im, sx + 6, sy - 3, sx + 18, sy - 15, P["blade_hi"], 1)
        px(im, sx + 19, sy - 16, P["blade_hi"])
    elif sword_mode == "windup":
        # Sword pulled back overhead
        rect(im, sx - 4, sy - 4, sx, sy - 1, P["leather"])
        line(im, sx - 3, sy - 4, sx - 15, sy - 16, P["blade_mid"], 2)
        line(im, sx - 3, sy - 5, sx - 15, sy - 17, P["blade_hi"], 1)
        line(im, sx - 6, sy - 2, sx - 1, sy - 7, P["gold_hi"], 1)
    elif sword_mode == "slash":
        # Extended forward cleave + bright pixel slash arc!
        rect(im, sx, sy, sx + 5, sy + 2, P["leather"])
        line(im, sx + 4, sy + 1, sx + 20, sy + 4, P["blade_hi"], 2)
        line(im, sx + 4, sy - 2, sx + 4, sy + 4, P["gold_hi"], 1)
        # Luminous crescent slash trail
        arc_col1 = (255, 248, 200, 230) if slash_phase == 1 else (255, 210, 110, 160)
        arc_col2 = (140, 220, 255, 190) if slash_phase == 1 else (255, 140, 60, 120)
        for deg in range(-75, 55, 4):
            rad = math.radians(deg)
            rx = int(cx + 8 + math.cos(rad) * 20)
            ry = int(ty + 4 + math.sin(rad) * 18)
            px(im, rx, ry, arc_col1)
            px(im, rx - 1, ry, arc_col2)
            if slash_phase == 1:
                px(im, rx + 1, ry, (255, 255, 255, 240))
    elif sword_mode == "follow":
        rect(im, sx, sy + 1, sx + 4, sy + 3, P["leather"])
        line(im, sx + 4, sy + 2, sx + 17, sy + 10, P["blade_mid"], 2)
        line(im, sx + 4, sy + 2, sx + 17, sy + 9, P["blade_hi"], 1)
    elif sword_mode == "cast":
        # Sword raised vertically, glowing magic runes!
        rect(im, sx - 1, sy - 3, sx + 3, sy, P["leather"])
        line(im, sx + 1, sy - 3, sx + 1, sy - 22, P["blade_hi"], 2)
        line(im, sx - 2, sy - 4, sx + 4, sy - 4, P["gold_hi"], 1)
        # Arcane sparkle ring around blade tip
        for k in range(8):
            ang = k * math.pi / 4.0 + f * 0.5
            rx = int(sx + 1 + math.cos(ang) * (5 + (f % 2)))
            ry = int(sy - 18 + math.sin(ang) * (5 + (f % 2)))
            px(im, rx, ry, (120, 240, 255, 220) if k % 2 == 0 else (255, 228, 120, 230))
        ellipse(im, sx + 1, sy - 18, 3, 3, (255, 250, 210, int(180 * cast_glow)))
    elif sword_mode == "defend":
        # Diagonal guard stance + shimmering blue-gold guard aura
        rect(im, sx - 2, sy - 1, sx + 3, sy + 2, P["leather"])
        line(im, sx + 4, sy + 9, sx + 8, sy - 11, P["blade_hi"], 2)
        line(im, sx + 2, sy + 5, sx + 9, sy + 5, P["gold_hi"], 1)
        for dy in range(-12, 12, 2):
            ax = sx + 10 + int(math.cos(dy * 0.12) * 3)
            px(im, ax, sy + dy, (130, 215, 255, 190))
            px(im, ax + 1, sy + dy, (255, 232, 145, 150))
    elif sword_mode == "hurt":
        rect(im, sx - 3, sy + 1, sx + 1, sy + 3, P["leather"])
        line(im, sx - 2, sy + 2, sx - 12, sy + 11, P["blade_sh"], 2)
    elif sword_mode == "victory":
        # Sword thrust high toward the moon!
        rect(im, sx - 1, sy - 6, sx + 3, sy - 2, P["leather"])
        line(im, sx + 1, sy - 6, sx + 4, sy - 25, P["blade_hi"], 2)
        line(im, sx - 2, sy - 6, sx + 5, sy - 6, P["gold_hi"], 1)
        if f in (2, 3, 4):
            # Star glint at blade tip
            gx, gy = sx + 4, sy - 25
            for d in range(-4, 5):
                px(im, gx + d, gy, (255, 250, 190, 230))
                px(im, gx, gy + d, (255, 250, 190, 230))

    add_pixel_outline(im, P["outline"])
    return im


def generate_hero_assets():
    states = ["idle", "attack", "cast", "defend", "hurt", "victory"]
    sheet = Image.new("RGBA", (64 * 6, 64 * 6), (0, 0, 0, 0))
    for row, st in enumerate(states):
        for col in range(6):
            frame = draw_hero_frame(st, col)
            sheet.paste(frame, (col * 64, row * 64))
    path = os.path.join(SPRITE_DIR, "hero_sheet.png")
    sheet.save(path)
    print(f"Saved {path}")

    # Crisp 48x48 portrait bust for HUD status card
    port = Image.new("RGBA", (48, 48), (22, 30, 48, 255))
    P = HERO_PAL
    # Radial moonlit backdrop
    for y in range(48):
        for x in range(48):
            d = math.hypot(x - 24, y - 20)
            v = max(0.0, 1.0 - d / 32.0)
            px(port, x, y, (int(18 + 30 * v), int(28 + 44 * v), int(48 + 52 * v), 255))
    # Shoulders & crimson cloak
    ellipse(port, 24, 44, 18, 12, P["cloak_mid"])
    ellipse(port, 24, 41, 14, 7, P["cloak_hi"])
    rect(port, 16, 36, 32, 46, P["tunic_mid"])
    rect(port, 14, 34, 34, 38, P["scarf"])
    rect(port, 22, 35, 26, 39, P["gold_hi"])
    # Head
    ellipse(port, 24, 22, 10, 11, P["skin_mid"])
    ellipse(port, 25, 21, 8, 9, P["skin_hi"])
    # Eyes
    rect(port, 20, 21, 22, 23, P["eye"])
    px(port, 20, 21, (245, 252, 255, 255))
    rect(port, 27, 21, 29, 23, P["eye"])
    px(port, 27, 21, (245, 252, 255, 255))
    # Hair
    ellipse(port, 24, 13, 12, 7, P["hair_mid"])
    ellipse(port, 25, 11, 9, 4, P["hair_hi"])
    rect(port, 13, 13, 17, 25, P["hair_sh"])
    rect(port, 31, 13, 35, 23, P["hair_mid"])
    rect(port, 15, 15, 33, 16, P["scarf"])
    # Decorative gold frame
    for i in range(48):
        px(port, i, 0, P["gold_mid"])
        px(port, i, 47, P["gold_sh"])
        px(port, 0, i, P["gold_mid"])
        px(port, 47, i, P["gold_sh"])
    port.save(os.path.join(SPRITE_DIR, "hero_portrait.png"))
    print("Saved hero_portrait.png")


# ---------------------------------------------------------------------------
# 2. ORIGINAL BOSS SPRITE SHEET: 「幽林古灵·荆棘守卫」 (128x128, 6 rows x 8 cols)
#    Towering mossy stone & ancient heartwood guardian with spiraling thorn
#    antlers, glowing cyan/crimson core eye, and floating rune-carved gauntlets.
# ---------------------------------------------------------------------------
BOSS_PAL = {
    "outline": (14, 18, 22, 255),
    "stone_hi": (128, 144, 146, 255),
    "stone_mid": (84, 98, 104, 255),
    "stone_sh": (52, 62, 70, 255),
    "stone_dk": (30, 36, 44, 255),
    "bark_hi": (108, 76, 58, 255),
    "bark_mid": (74, 50, 38, 255),
    "bark_sh": (44, 28, 24, 255),
    "moss_hi": (98, 172, 102, 255),
    "moss_mid": (54, 118, 68, 255),
    "moss_sh": (28, 68, 44, 255),
    "thorn": (110, 44, 62, 255),
    "thorn_hi": (172, 74, 92, 255),
    "cyan_core": (180, 255, 242, 255),
    "cyan_glow": (62, 232, 198, 255),
    "cyan_dim": (24, 128, 118, 255),
    "crim_core": (255, 232, 168, 255),
    "crim_glow": (255, 76, 86, 255),
    "crim_dim": (152, 28, 48, 255),
}


def draw_stone_block(im, cx, cy, rx, ry, pal):
    """Shaded carved ancient stone body segment with moss cap and bevel highlights."""
    for y in range(int(cy - ry), int(cy + ry) + 1):
        for x in range(int(cx - rx), int(cx + rx) + 1):
            dx = (x - cx) / max(rx, 1)
            dy = (y - cy) / max(ry, 1)
            if dx * dx + dy * dy <= 1.0:
                # Subtle rocky noise
                h = ((x * 37 + y * 17) ^ (x * 13)) & 15
                if dy < -0.58 and h < 11:
                    col = pal["moss_hi"] if (dy < -0.75 or dx < 0) else pal["moss_mid"]
                elif dy < -0.45 and h < 6:
                    col = pal["moss_sh"]
                elif dx < -0.35 and dy < 0.2:
                    col = pal["stone_hi"] if h > 4 else pal["stone_mid"]
                elif dx > 0.45 or dy > 0.55:
                    col = pal["stone_dk"] if dy > 0.72 else pal["stone_sh"]
                else:
                    col = pal["stone_mid"] if h > 3 else pal["stone_sh"]
                px(im, x, y, col)


def draw_boss_frame(state: str, f: int) -> Image.Image:
    im = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    P = BOSS_PAL
    cx, cy = 70, 72

    breath = int(round(math.sin(f * math.pi / 3.0) * 2.5))
    crimson = state == "charge"
    broken = state == "break"
    dissolve = 0.0

    arm_l_off = (0, int(round(math.sin(f * math.pi / 3.0) * 3.0)))
    arm_r_off = (0, int(round(math.cos(f * math.pi / 3.0) * 3.0)))
    body_dx = 0
    body_dy = breath

    if state == "charge":
        body_dy = -3 + (f % 2)
        arm_l_off = (-10, -18 - (f % 3))
        arm_r_off = (10, -18 - (f % 3))
    elif state == "attack":
        # Massive left-ward vine/gauntlet slam toward hero on the left (kept cleanly inside 128x128)
        seq = [
            (4, -2, (6, -10), (6, -6)),
            (7, -4, (10, -14), (8, -8)),
            (-5, 3, (-14, 7), (-10, 4)),
            (-6, 5, (-16, 11), (-12, 7)),
            (-3, 2, (-10, 5), (-6, 3)),
            (0, 0, (-2, 0), (0, 0)),
        ]
        body_dx, body_dy, arm_l_off, arm_r_off = seq[f % 6]
    elif state == "hurt":
        body_dx = [8, 11, 6, 3][f % 4]
        body_dy = [-2, -3, -1, 0][f % 4]
        arm_l_off = (6, -4)
        arm_r_off = (10, 2)
    elif state == "break":
        body_dy = 12 + (f % 2)
        body_dx = 2
        arm_l_off = (-6, 16)
        arm_r_off = (6, 16)
    elif state == "defeat":
        dissolve = f / 7.0
        body_dy = int(dissolve * 14)

    bx = cx + body_dx
    by = cy + body_dy

    # Ground shadow
    if dissolve < 0.85:
        ellipse(im, bx, 116, int(34 * (1.0 - dissolve * 0.5)), 6, (10, 14, 22, 110))

    # 1. Twisted ancient bark antlers / crown horns behind head
    for side in (-1, 1):
        hx0, hy0 = bx + side * 14, by - 30
        hx1, hy1 = bx + side * 34, by - 52
        hx2, hy2 = bx + side * 42, by - 42
        line(im, hx0, hy0, hx1, hy1, P["bark_mid"], 4)
        line(im, hx0, hy0 - 1, hx1, hy1 - 1, P["bark_hi"], 2)
        line(im, hx1, hy1, hx2, hy2, P["bark_sh"], 3)
        # Branching twigs & hanging glowing moss vines
        line(im, bx + side * 24, by - 41, bx + side * 22, by - 55, P["bark_hi"], 2)
        line(im, bx + side * 28, by - 45, bx + side * 38, by - 56, P["bark_mid"], 2)
        # Hanging vine strands
        vine_sway = int(math.sin(f * 1.1 + side) * 2)
        for vx_off, vlen in [(22, 18), (33, 24)]:
            vx = bx + side * vx_off
            vy = by - 42
            line(im, vx, vy, vx + vine_sway, vy + vlen, P["moss_mid"], 2)
            px(im, vx + vine_sway, vy + vlen, P["cyan_glow"] if not crimson else P["crim_glow"])
            px(im, vx + vine_sway, vy + vlen - 4, P["thorn_hi"])

    # 2. Rooted stone pedestal lower body & creeping roots
    draw_stone_block(im, bx - 12, by + 26, 13, 18, P)
    draw_stone_block(im, bx + 12, by + 26, 13, 18, P)
    # Roots spreading across ground
    for rx, ry in [(-24, 38), (-16, 42), (0, 41), (18, 42), (26, 38)]:
        line(im, bx + rx // 2, by + 24, bx + rx, by + ry, P["bark_mid"], 3)
        line(im, bx + rx // 2, by + 23, bx + rx, by + ry - 1, P["bark_hi"], 1)

    # 3. Massive armored stone-and-heartwood torso & broad shoulders
    draw_stone_block(im, bx, by, 24, 24, P)
    # Carved stone pauldrons (shoulders)
    draw_stone_block(im, bx - 22, by - 14, 15, 13, P)
    draw_stone_block(im, bx + 22, by - 14, 15, 13, P)
    # Thorny bramble bands across chest & shoulders
    line(im, bx - 24, by - 10, bx + 24, by + 6, P["bark_sh"], 3)
    line(im, bx - 22, by - 11, bx + 22, by + 5, P["thorn"], 1)
    for tx, ty in [(-18, -8), (-8, -4), (4, 0), (16, 4)]:
        px(im, bx + tx, by + ty - 2, P["thorn_hi"])
        px(im, bx + tx + 1, by + ty + 2, P["thorn_hi"])

    # 4. Monolith Head / Mask with rune carvings
    draw_stone_block(im, bx, by - 26, 15, 14, P)
    # Brow ridge
    rect(im, bx - 11, by - 31, bx + 11, by - 27, P["stone_dk"])
    rect(im, bx - 10, by - 32, bx + 10, by - 31, P["moss_hi"])
    # Glowing Spirit Eyes on mask
    eye_c = P["crim_core"] if crimson else (P["stone_sh"] if broken else P["cyan_core"])
    eye_g = P["crim_glow"] if crimson else (P["cyan_dim"] if broken else P["cyan_glow"])
    for ex in (bx - 6, bx + 5):
        rect(im, ex - 2, by - 26, ex + 2, by - 24, eye_g)
        rect(im, ex - 1, by - 25, ex + 1, by - 25, eye_c)

    # 5. Hollow Ancient Core Eye in chest (pulsing cyan-emerald or crimson-gold)
    ellipse(im, bx, by - 2, 10, 11, P["stone_dk"])
    ellipse(im, bx, by - 2, 8, 9, P["bark_sh"])
    pulse = 1 if (f % 3 == 1) else 0
    if broken:
        ellipse(im, bx, by - 2, 5, 5, P["cyan_dim"])
        line(im, bx - 6, by - 6, bx + 6, by + 4, P["stone_dk"], 1)
    else:
        c_dim = P["crim_dim"] if crimson else P["cyan_dim"]
        c_glow = P["crim_glow"] if crimson else P["cyan_glow"]
        c_core = P["crim_core"] if crimson else P["cyan_core"]
        ellipse(im, bx, by - 2, 7 + pulse, 8 + pulse, c_dim)
        ellipse(im, bx, by - 2, 5 + pulse, 6 + pulse, c_glow)
        ellipse(im, bx, by - 2, 3, 4, c_core)
        # Vertical spirit iris slit
        rect(im, bx, by - 5, bx, by + 1, (16, 40, 48, 255) if not crimson else (90, 16, 22, 255))

    # Glowing ancient runes etched on shoulders & legs
    rune_c = P["crim_glow"] if crimson else (P["cyan_dim"] if broken else P["cyan_glow"])
    for rx, ry in [(-22, -14), (22, -14), (-12, 24), (12, 24)]:
        px(im, bx + rx, by + ry - 3, rune_c)
        px(im, bx + rx - 2, by + ry, rune_c)
        px(im, bx + rx + 2, by + ry, rune_c)
        px(im, bx + rx, by + ry + 3, rune_c)
        px(im, bx + rx, by + ry, P["cyan_core"] if not crimson else P["crim_core"])

    # 6. Floating Rune Stone Gauntlets / Vine Claws (left front, right back)
    # Right gauntlet (further back)
    rgx, rgy = bx + 36 + arm_r_off[0], by + 4 + arm_r_off[1]
    line(im, bx + 24, by - 8, rgx, rgy, P["moss_sh"], 3)
    draw_stone_block(im, rgx, rgy, 11, 12, P)
    # Claws
    for c_i in (-6, 0, 6):
        line(im, rgx + c_i, rgy + 9, rgx + c_i - 2, rgy + 18, P["thorn_hi"], 2)

    # Left gauntlet (primary striking claw facing hero on left)
    lgx, lgy = bx - 36 + arm_l_off[0], by + 4 + arm_l_off[1]
    line(im, bx - 24, by - 8, lgx, lgy, P["bark_mid"], 4)
    line(im, bx - 24, by - 9, lgx, lgy - 1, P["moss_mid"], 2)
    draw_stone_block(im, lgx, lgy, 12, 13, P)
    px(im, lgx, lgy, rune_c)
    px(im, lgx - 2, lgy, rune_c)
    px(im, lgx + 2, lgy, rune_c)
    for c_i in (-6, 0, 6):
        line(im, lgx - 6, lgy + c_i, lgx - 16, lgy + c_i + 4, P["thorn_hi"], 2)

    # 7. State-specific VFX baked crisply into frames
    if state == "attack" and f in (2, 3):
        # Wicked crimson-emerald claw slash streaks to the left!
        for k in range(3):
            y_off = -12 + k * 12
            line(im, lgx - 14, lgy + y_off - 8, max(2, lgx - 36), lgy + y_off + 12, P["crim_glow"] if k == 1 else P["cyan_glow"], 2)
            line(im, lgx - 14, lgy + y_off - 7, max(2, lgx - 34), lgy + y_off + 11, (255, 250, 220, 230), 1)
    elif state == "charge":
        # Swirling crimson/emerald energy motes converging into core
        for k in range(10):
            ang = k * (2 * math.pi / 10) + f * 0.45
            rad = 38 - (f % 3) * 6
            mx = int(bx + math.cos(ang) * rad)
            my = int(by - 4 + math.sin(ang) * rad * 0.8)
            col = P["crim_core"] if k % 2 == 0 else P["crim_glow"]
            rect(im, mx - 1, my - 1, mx + 1, my + 1, col)
    elif state == "break":
        # Orbiting golden stun stars above broken head
        for k in range(3):
            ang = k * (2 * math.pi / 3) + f * 0.8
            sx = int(bx + math.cos(ang) * 18)
            sy = int(by - 46 + math.sin(ang) * 5)
            px(im, sx, sy, (255, 245, 160, 255))
            px(im, sx - 1, sy, (255, 200, 70, 230))
            px(im, sx + 1, sy, (255, 200, 70, 230))
            px(im, sx, sy - 1, (255, 200, 70, 230))
            px(im, sx, sy + 1, (255, 200, 70, 230))

    add_pixel_outline(im, P["outline"])

    # Defeat dissolve effect: organic pixel-wise spirit fracturing & ascending wisps
    if state == "defeat" and f > 0:
        pix = im.load()
        rng = random.Random(900 + f)
        for y in range(128):
            for x in range(128):
                r, g, b, a = pix[x, y]
                if a > 0:
                    # Organic hash (no diagonal banding)
                    hh = ((x * 374761393 + y * 668265263) ^ ((x * 1274126177) >> 13)) & 0xFFFFFFFF
                    hh = ((hh ^ (hh >> 15)) * 2246822519) & 0xFFFFFFFF
                    noise = (hh & 255) / 255.0
                    thresh = dissolve * 1.18 - (1.0 - y / 128.0) * 0.25
                    if noise < thresh:
                        pix[x, y] = (0, 0, 0, 0)
                    elif noise < thresh + 0.14:
                        pix[x, y] = P["cyan_core"]
        # Ascending glowing spirit sparks
        for _ in range(int(20 + 25 * dissolve)):
            wx = rng.randint(24, 104)
            wy = rng.randint(max(4, int(90 - dissolve * 82)), 112)
            col = P["cyan_core"] if rng.random() < 0.5 else P["cyan_glow"]
            rect(im, wx, wy, wx + 1, wy + 1, col)

    return im


def generate_boss_assets():
    states = ["idle", "charge", "attack", "hurt", "break", "defeat"]
    sheet = Image.new("RGBA", (128 * 8, 128 * 6), (0, 0, 0, 0))
    for row, st in enumerate(states):
        frame_count = 8 if st == "defeat" else 6
        for col in range(8):
            idx = col if col < frame_count else frame_count - 1
            frame = draw_boss_frame(st, idx)
            sheet.paste(frame, (col * 128, row * 128))
    path = os.path.join(SPRITE_DIR, "boss_thorn_warden_sheet.png")
    sheet.save(path)
    print(f"Saved {path}")


# ---------------------------------------------------------------------------
# 3. ENVIRONMENT PIXEL TEXTURES (Altar stone, glowing runes, puddles, trees, flames)
# ---------------------------------------------------------------------------
def generate_environment_textures():
    # A. Circular Ancient Altar Floor (256x256 pixel art upscaled/kept crisp with nearest)
    S = 256
    cx, cy = S // 2, S // 2
    albedo = Image.new("RGBA", (S, S), (34, 42, 48, 255))
    emissive = Image.new("RGBA", (S, S), (0, 0, 0, 255))
    rough = Image.new("L", (S, S), 220)

    apix, epix, rpix = albedo.load(), emissive.load(), rough.load()
    for y in range(S):
        for x in range(S):
            dx, dy = x - cx, y - cy
            dist = math.hypot(dx, dy)
            ang = math.atan2(dy, dx)
            # Radial stone flagstone pattern
            ring = int(dist // 18)
            sectors = max(8, ring * 6)
            sec_ang = (ang + math.pi) / (2 * math.pi) * sectors
            is_mortar = (abs((dist % 18) - 0.5) < 1.2) or (abs((sec_ang % 1.0) - 0.5) > 0.46 and dist > 20)

            # Organic pixel hash for weathered stone variation
            h = ((x * 73 + y * 139 + ring * 29) ^ (x * 19 - y * 31)) & 255
            tile_seed = ((ring * 53 + int(sec_ang) * 97) & 31) - 15

            base_r = 56 + tile_seed // 2 + (h % 9) - 4
            base_g = 64 + tile_seed // 2 + (h % 9) - 4
            base_b = 76 + tile_seed // 2 + (h % 9) - 4

            if is_mortar:
                # Mossy mortar cracks near outer rim
                if dist > 78 and (h % 5 < 3):
                    base_r, base_g, base_b = 34, 68, 46
                else:
                    base_r, base_g, base_b = 26, 32, 40

            # Outer moss border
            if dist > 106 and (h % 7 < 4):
                base_r, base_g, base_b = 38 + (h % 14), 76 + (h % 20), 48 + (h % 10)

            # Reflective rainwater puddles (organic wavy edges on altar floor)
            wobble = math.sin(x * 0.14 + y * 0.09) * 0.16 + math.cos(x * 0.08 - y * 0.13) * 0.14
            p1 = ((x - 86) / 25.0) ** 2 + ((y - 162) / 15.0) ** 2 + wobble
            p2 = ((x - 168) / 21.0) ** 2 + ((y - 102) / 13.0) ** 2 - wobble
            p3 = ((x - 134) / 19.0) ** 2 + ((y - 190) / 10.0) ** 2 + wobble * 0.8
            in_puddle = (p1 < 0.92) or (p2 < 0.92) or (p3 < 0.92)
            puddle_rim = (not in_puddle) and ((p1 < 1.06) or (p2 < 1.06) or (p3 < 1.06))
            if in_puddle:
                base_r = int(base_r * 0.56 + 10)
                base_g = int(base_g * 0.68 + 16)
                base_b = int(base_b * 0.86 + 26)
                rpix[x, y] = 18  # Mirror-like wet sheen!
            elif puddle_rim:
                base_r = int(base_r * 0.78)
                base_g = int(base_g * 0.84)
                base_b = int(base_b * 0.92)
                rpix[x, y] = 95
            else:
                rpix[x, y] = 235 if is_mortar else 198

            # Ancient carved glowing rune circles!
            on_inner_ring = abs(dist - 44.0) < 2.2
            on_outer_ring = abs(dist - 88.0) < 2.4
            on_spoke = (44.0 < dist < 88.0) and (abs(((ang + math.pi) / (math.pi / 4.0)) % 1.0 - 0.5) < 0.045)
            # Rune glyph blocks between rings
            on_glyph = (56.0 < dist < 74.0) and (abs(((ang + math.pi + 0.39) / (math.pi / 4.0)) % 1.0 - 0.5) < 0.09) and ((int(dist) // 3 + int(ang * 12)) % 2 == 0)
            if on_inner_ring or on_outer_ring or on_spoke or on_glyph:
                base_r, base_g, base_b = 90, 224, 206
                epix[x, y] = (54, 215, 195, 255)
                rpix[x, y] = 90

            apix[x, y] = (max(0, min(255, base_r)), max(0, min(255, base_g)), max(0, min(255, base_b)), 255)

    albedo.save(os.path.join(TEX_DIR, "altar_floor_albedo.png"))
    emissive.save(os.path.join(TEX_DIR, "altar_floor_emission.png"))
    rough.save(os.path.join(TEX_DIR, "altar_floor_roughness.png"))

    # B. Ruined Stone Pillar Texture (64x128)
    pil = Image.new("RGBA", (64, 128), (62, 72, 82, 255))
    ppix = pil.load()
    for y in range(128):
        for x in range(64):
            h = ((x * 41 + y * 83) ^ (x * 17)) & 31
            flute = int(math.sin(x / 64.0 * math.pi * 12) * 10)
            r = 66 + flute + (h % 9) - 4
            g = 76 + flute + (h % 9) - 4
            b = 88 + flute + (h % 9) - 4
            if y % 28 == 0 or (x % 32 == 0 and (y // 28) % 2 == 0):
                r, g, b = 30, 36, 44
            # Moss creeping from base and top cracks
            if (y > 96 and h < 20) or (y < 20 and h < 14):
                r, g, b = 42 + (h % 12), 86 + (h % 20), 54 + (h % 10)
            ppix[x, y] = (max(0, min(255, r)), max(0, min(255, g)), max(0, min(255, b)), 255)
    pil.save(os.path.join(TEX_DIR, "pillar_stone.png"))

    # C. Ancient Forest Tree Silhouette (128x160) with moonlit teal rim
    tree = Image.new("RGBA", (128, 160), (0, 0, 0, 0))
    # Gnarled trunk
    rect(tree, 56, 78, 72, 158, (22, 28, 38, 255))
    rect(tree, 54, 136, 74, 158, (18, 24, 34, 255))
    rect(tree, 58, 82, 62, 156, (34, 48, 62, 255))  # Moonlit left rim
    # Layered pine/ancient canopy boughs
    tiers = [(64, 32, 24, 18), (64, 52, 38, 20), (64, 74, 50, 22), (64, 96, 56, 20)]
    for tx, ty, rx, ry in tiers:
        ellipse(tree, tx, ty, rx, ry, (18, 30, 42, 255))
        ellipse(tree, tx - 5, ty - 4, int(rx * 0.8), int(ry * 0.65), (28, 48, 62, 255))
        ellipse(tree, tx - 8, ty - 7, int(rx * 0.45), int(ry * 0.35), (46, 78, 94, 255))
    tree.save(os.path.join(TEX_DIR, "forest_tree.png"))

    # D. Foliage tuft (32x32)
    grass = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    blades = [(16, 30, 6, 12), (16, 30, 12, 6), (16, 30, 18, 5), (16, 30, 24, 10), (16, 30, 27, 16)]
    for i, (x0, y0, x1, y1) in enumerate(blades):
        col = (44, 96, 62, 255) if i % 2 == 0 else (66, 132, 82, 255)
        line(grass, x0, y0, x1, y1, col, 2)
        px(grass, x1, y1, (108, 178, 114, 255))
    grass.save(os.path.join(TEX_DIR, "foliage_tuft.png"))

    # E. Glowing Forest Mushroom (32x32)
    mush = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    # Two mushrooms
    for mx, my, s in [(12, 22, 1.0), (22, 25, 0.72)]:
        rect(mush, mx - 2 * s, my, mx + 2 * s, 30, (166, 186, 188, 255))
        ellipse(mush, mx, my - 2 * s, int(7 * s), int(5 * s), (36, 168, 162, 255))
        ellipse(mush, mx - 1, my - 3 * s, int(5 * s), int(3 * s), (104, 244, 224, 255))
        px(mush, mx - 2, int(my - 4 * s), (220, 255, 248, 255))
        px(mush, mx + 2, int(my - 2 * s), (220, 255, 248, 255))
    add_pixel_outline(mush, (16, 26, 32, 255))
    mush.save(os.path.join(TEX_DIR, "glow_mushroom.png"))

    # F. Brazier Flame 4-frame Sheet (128x32, 32x32 each)
    flame_sheet = Image.new("RGBA", (128, 32), (0, 0, 0, 0))
    for f in range(4):
        fl = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
        sway = int(math.sin(f * math.pi / 2.0) * 2.5)
        ellipse(fl, 16, 23, 9, 7, (218, 66, 24, 220))
        ellipse(fl, 16 + sway // 2, 18, 7, 9, (250, 126, 32, 235))
        ellipse(fl, 16 + sway, 13, 4, 7, (255, 196, 62, 245))
        ellipse(fl, 16 + sway // 2, 21, 4, 5, (255, 248, 196, 255))
        # Floating sparks
        px(fl, 12 + sway, 5 + (f % 2) * 2, (255, 210, 90, 240))
        px(fl, 21 - sway, 7 + ((f + 1) % 2) * 2, (255, 150, 50, 230))
        flame_sheet.paste(fl, (f * 32, 0))
    flame_sheet.save(os.path.join(TEX_DIR, "brazier_flame_sheet.png"))

    # G. Soft Moon Disc Texture (128x128)
    moon = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    mp = moon.load()
    for y in range(128):
        for x in range(128):
            d = math.hypot(x - 64, y - 64)
            if d < 26:
                # Pale moon surface with subtle craters
                crater = 12 if math.hypot(x - 56, y - 58) < 6 or math.hypot(x - 72, y - 69) < 8 else 0
                mp[x, y] = (232 - crater, 244 - crater, 255 - crater // 2, 255)
            elif d < 62:
                t = max(0.0, 1.0 - (d - 26) / 36.0)
                a = int((t ** 2.2) * 165)
                mp[x, y] = (176, 212, 255, a)
    moon.save(os.path.join(TEX_DIR, "moon_halo.png"))
    print("Saved environment textures")


# ---------------------------------------------------------------------------
# 4. CRISP 32x32 PIXEL UI ICONS (Skills, Commands, Break Shield, Loot)
# ---------------------------------------------------------------------------
def make_icon(name: str, draw_fn):
    im = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    draw_fn(im)
    add_pixel_outline(im, (18, 16, 28, 255))
    im.save(os.path.join(ICON_DIR, f"{name}.png"))


def generate_ui_icons():
    # Normal attack (silver sword)
    def d_attack(im):
        line(im, 7, 25, 25, 7, (190, 212, 236, 255), 3)
        line(im, 8, 24, 25, 7, (250, 254, 255, 255), 1)
        line(im, 8, 18, 14, 24, (238, 192, 82, 255), 2)
        line(im, 5, 27, 9, 23, (158, 98, 52, 255), 2)

    # Flame Slash (fiery crimson blade)
    def d_flame(im):
        ellipse(im, 16, 17, 10, 10, (235, 72, 28, 230))
        ellipse(im, 17, 14, 7, 8, (255, 162, 42, 245))
        ellipse(im, 16, 16, 4, 5, (255, 244, 168, 255))
        line(im, 6, 25, 26, 6, (255, 250, 224, 255), 2)

    # Dawn Combo (triple golden slash arcs)
    def d_dawn(im):
        for off, col in [(-5, (255, 192, 64, 255)), (0, (255, 242, 152, 255)), (5, (255, 162, 52, 255))]:
            line(im, 5, 24 + off, 26, 7 + off, col, 2)
            line(im, 7, 23 + off, 25, 8 + off, (255, 255, 235, 255), 1)

    # Starlight Heal (glowing emerald-gold star & cross)
    def d_heal(im):
        ellipse(im, 16, 16, 10, 10, (44, 198, 156, 200))
        rect(im, 13, 6, 19, 26, (164, 255, 224, 255))
        rect(im, 6, 13, 26, 19, (164, 255, 224, 255))
        rect(im, 14, 9, 18, 23, (245, 255, 232, 255))
        rect(im, 9, 14, 23, 18, (245, 255, 232, 255))

    # Holy Barrier (golden runed hexagonal shield)
    def d_barrier(im):
        ellipse(im, 16, 15, 10, 11, (226, 178, 66, 255))
        ellipse(im, 16, 15, 7, 8, (118, 212, 255, 255))
        ellipse(im, 14, 12, 3, 4, (240, 252, 255, 255))

    # Defend (iron kite shield)
    def d_defend(im):
        rect(im, 8, 6, 24, 18, (132, 152, 178, 255))
        ellipse(im, 16, 18, 8, 8, (112, 132, 160, 255))
        rect(im, 10, 8, 22, 16, (182, 202, 226, 255))
        rect(im, 15, 8, 17, 23, (236, 194, 88, 255))
        rect(im, 10, 13, 22, 15, (236, 194, 88, 255))

    # Tactics / Reset (parchment scroll & compass)
    def d_tactics(im):
        rect(im, 8, 6, 24, 26, (232, 210, 168, 255))
        rect(im, 6, 5, 26, 8, (186, 142, 86, 255))
        rect(im, 6, 24, 26, 27, (186, 142, 86, 255))
        for y in (12, 16, 20):
            line(im, 11, y, 21, y, (112, 84, 58, 255), 1)

    # Break Shield Active (cyan-gold diamond crystal)
    def d_shield_on(im):
        for y in range(4, 28):
            w = 11 - abs(y - 16) * 11 // 12
            for x in range(16 - w, 16 + w + 1):
                c = (255, 230, 128, 255) if abs(x - 16) >= w - 2 else ((104, 236, 224, 255) if x < 16 else (58, 182, 198, 255))
                px(im, x, y, c)
        rect(im, 13, 10, 15, 14, (240, 255, 255, 255))

    # Break Shield Shattered (dark cracked diamond)
    def d_shield_off(im):
        for y in range(5, 27):
            w = 10 - abs(y - 16) * 10 // 11
            for x in range(16 - w, 16 + w + 1):
                if abs((x - 16) - (y - 16) // 2) <= 1:
                    continue
                px(im, x, y, (56, 62, 74, 220))

    # Loot 1: 幽光古灵核心 (Luminous Emerald Spirit Core)
    def d_loot_core(im):
        ellipse(im, 16, 16, 11, 11, (38, 164, 142, 220))
        ellipse(im, 16, 16, 8, 9, (92, 244, 208, 255))
        ellipse(im, 15, 14, 4, 5, (232, 255, 246, 255))
        line(im, 7, 16, 12, 16, (218, 178, 84, 255), 2)
        line(im, 20, 16, 25, 16, (218, 178, 84, 255), 2)

    # Loot 2: 森林徽章 (Gold & Emerald Forest Crest)
    def d_loot_badge(im):
        ellipse(im, 16, 16, 11, 11, (226, 178, 66, 255))
        ellipse(im, 16, 16, 8, 8, (46, 126, 78, 255))
        # Leaf emblem
        ellipse(im, 16, 15, 4, 6, (124, 226, 134, 255))
        line(im, 16, 10, 16, 22, (240, 255, 208, 255), 1)

    # Warning icon
    def d_warning(im):
        for y in range(5, 27):
            w = (y - 5) * 12 // 22
            for x in range(16 - w, 16 + w + 1):
                px(im, x, y, (245, 76, 66, 255) if abs(x - 16) >= w - 1 else (255, 198, 72, 255))
        rect(im, 15, 11, 17, 19, (34, 18, 22, 255))
        rect(im, 15, 21, 17, 23, (34, 18, 22, 255))

    for nm, fn in [
        ("icon_attack", d_attack),
        ("icon_flame_slash", d_flame),
        ("icon_dawn_combo", d_dawn),
        ("icon_starlight_heal", d_heal),
        ("icon_holy_barrier", d_barrier),
        ("icon_defend", d_defend),
        ("icon_tactics", d_tactics),
        ("icon_shield_on", d_shield_on),
        ("icon_shield_broken", d_shield_off),
        ("icon_loot_core", d_loot_core),
        ("icon_loot_badge", d_loot_badge),
        ("icon_warning", d_warning),
    ]:
        make_icon(nm, fn)
    print("Saved 12 UI icons")


if __name__ == "__main__":
    generate_hero_assets()
    generate_boss_assets()
    generate_environment_textures()
    generate_ui_icons()
