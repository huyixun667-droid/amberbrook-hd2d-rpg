"""
100% Original Pixel Art Generator for HD-2D RPG NPCs & Portraits.
Generates:
- 7 NPC sprite sheets (128x48, 4 frames of 32x48 idle breathing/animation)
- 7 NPC 64x64 pixel-art bust portraits with shading, lighting, and distinct outfits
- 1 Traveler protagonist sprite sheet (128x48) for standalone stage 2/3 test scenes
- Soft elliptical shadow texture + pixel interaction speech bubble icon
"""
import os
import math
from PIL import Image, ImageDraw

OUT_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "assets")
os.makedirs(OUT_DIR, exist_ok=True)

OUTLINE = (28, 20, 18, 255)
OUTLINE_SOFT = (46, 33, 28, 255)


def clamp(v, lo=0, hi=255):
    return max(lo, min(hi, int(v)))


def shade(color, factor):
    r, g, b = color[:3]
    a = color[3] if len(color) > 3 else 255
    return (clamp(r * factor), clamp(g * factor), clamp(b * factor), a)


def mix(c1, c2, t):
    return tuple(clamp(c1[i] * (1.0 - t) + c2[i] * t) for i in range(4))


def put_px(img, x, y, col):
    w, h = img.size
    if 0 <= x < w and 0 <= y < h:
        img.putpixel((int(x), int(y)), col)


def draw_rect(img, x0, y0, x1, y1, col):
    for y in range(int(y0), int(y1) + 1):
        for x in range(int(x0), int(x1) + 1):
            put_px(img, x, y, col)


def draw_ellipse(img, cx, cy, rx, ry, col):
    for y in range(int(cy - ry - 1), int(cy + ry + 2)):
        for x in range(int(cx - rx - 1), int(cx + rx + 2)):
            dx = (x - cx) / max(rx, 0.001)
            dy = (y - cy) / max(ry, 0.001)
            if dx * dx + dy * dy <= 1.0:
                put_px(img, x, y, col)


def add_pixel_outline(src, outline_col=OUTLINE):
    w, h = src.size
    dst = src.copy()
    px = src.load()
    dpx = dst.load()
    for y in range(h):
        for x in range(w):
            if px[x, y][3] == 0:
                has_n = False
                for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = x + ox, y + oy
                    if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] > 200:
                        has_n = True
                        break
                if has_n:
                    dpx[x, y] = outline_col
    return dst


NPC_SPECS = {
    "mera": {
        "name": "老板娘 梅拉",
        "skin": (244, 204, 174, 255),
        "hair": (152, 66, 40, 255),
        "hair_style": "braid_bun",
        "tunic": (156, 48, 56, 255),
        "accent": (242, 228, 202, 255),  # cream apron
        "pants": (92, 36, 42, 255),
        "boots": (68, 42, 30, 255),
        "prop": "mug",
        "hat": "ribbon",
        "hat_col": (236, 196, 108, 255),
        "eyes": (72, 46, 36, 255),
        "bg": (78, 42, 30, 255),
        "rim": (255, 198, 120, 255),
        "beard": None,
        "female": True,
    },
    "lorn": {
        "name": "吟游诗人 洛恩",
        "skin": (240, 204, 176, 255),
        "hair": (196, 146, 78, 255),
        "hair_style": "wavy",
        "tunic": (46, 118, 106, 255),
        "accent": (218, 174, 82, 255),  # gold trim
        "pants": (54, 64, 78, 255),
        "boots": (74, 48, 32, 255),
        "prop": "lute",
        "hat": "bard_cap",
        "hat_col": (38, 96, 74, 255),
        "eyes": (42, 92, 82, 255),
        "bg": (34, 62, 58, 255),
        "rim": (255, 214, 134, 255),
        "beard": None,
        "female": False,
    },
    "barton": {
        "name": "老猎人 巴顿",
        "skin": (216, 172, 140, 255),
        "hair": (132, 126, 122, 255),
        "hair_style": "short_rugged",
        "tunic": (92, 68, 48, 255),
        "accent": (166, 142, 112, 255),  # fur collar
        "pants": (58, 48, 40, 255),
        "boots": (48, 34, 24, 255),
        "prop": "bow_strap",
        "hat": "none",
        "hat_col": (92, 68, 48, 255),
        "eyes": (58, 52, 46, 255),
        "bg": (52, 42, 34, 255),
        "rim": (235, 178, 110, 255),
        "beard": "full_grey",
        "female": False,
    },
    "alan": {
        "name": "镇口守卫 艾伦",
        "skin": (236, 196, 166, 255),
        "hair": (84, 58, 42, 255),
        "hair_style": "short",
        "tunic": (56, 84, 134, 255),
        "accent": (184, 194, 206, 255),  # steel armor
        "pants": (52, 60, 74, 255),
        "boots": (60, 48, 42, 255),
        "prop": "spear",
        "hat": "helmet",
        "hat_col": (172, 182, 198, 255),
        "eyes": (44, 64, 92, 255),
        "bg": (38, 54, 78, 255),
        "rim": (236, 212, 152, 255),
        "beard": None,
        "female": False,
    },
    "grey": {
        "name": "铁匠 格雷",
        "skin": (214, 166, 134, 255),
        "hair": (46, 38, 36, 255),
        "hair_style": "short_rugged",
        "tunic": (176, 152, 126, 255),
        "accent": (94, 52, 34, 255),  # heavy leather apron
        "pants": (52, 44, 42, 255),
        "boots": (44, 34, 30, 255),
        "prop": "hammer",
        "hat": "bandana",
        "hat_col": (162, 56, 44, 255),
        "eyes": (52, 38, 32, 255),
        "bg": (72, 38, 28, 255),
        "rim": (255, 166, 92, 255),
        "beard": "stubble_dark",
        "female": False,
    },
    "fiona": {
        "name": "草药师 菲奥娜",
        "skin": (244, 210, 184, 255),
        "hair": (108, 72, 48, 255),
        "hair_style": "long_soft",
        "tunic": (74, 134, 92, 255),
        "accent": (216, 206, 174, 255),  # linen shawl
        "pants": (62, 92, 68, 255),
        "boots": (82, 58, 38, 255),
        "prop": "glow_herb",
        "hat": "flower_hood",
        "hat_col": (88, 152, 102, 255),
        "eyes": (46, 118, 76, 255),
        "bg": (34, 68, 54, 255),
        "rim": (164, 246, 210, 255),
        "beard": None,
        "female": True,
    },
    "otto": {
        "name": "镇长 老奥托",
        "skin": (236, 198, 172, 255),
        "hair": (224, 220, 214, 255),
        "hair_style": "elder_sides",
        "tunic": (118, 42, 56, 255),
        "accent": (228, 186, 86, 255),  # gold chain & trim
        "pants": (54, 42, 46, 255),
        "boots": (54, 38, 30, 255),
        "prop": "cane",
        "hat": "mayor_cap",
        "hat_col": (96, 36, 48, 255),
        "eyes": (60, 56, 62, 255),
        "bg": (64, 38, 48, 255),
        "rim": (246, 212, 136, 255),
        "beard": "mustache_white",
        "female": False,
    },
    "player": {
        "name": "旅人",
        "skin": (242, 204, 174, 255),
        "hair": (66, 52, 48, 255),
        "hair_style": "traveler",
        "tunic": (58, 104, 148, 255),
        "accent": (208, 76, 62, 255),  # crimson scarf
        "pants": (54, 52, 62, 255),
        "boots": (78, 50, 32, 255),
        "prop": "pack",
        "hat": "none",
        "hat_col": (58, 104, 148, 255),
        "eyes": (42, 58, 86, 255),
        "bg": (40, 56, 74, 255),
        "rim": (248, 212, 142, 255),
        "beard": None,
        "female": False,
    },
}


def render_sprite_frame(spec, frame_idx):
    """Render one 32x48 pixel character frame with breathing & subtle prop sway."""
    img = Image.new("RGBA", (32, 48), (0, 0, 0, 0))
    bob = 1 if frame_idx in (1, 2) else 0
    blink = frame_idx == 3
    sway = 1 if frame_idx == 2 else 0

    skin = spec["skin"]
    skin_sh = shade(skin, 0.84)
    skin_hi = shade(skin, 1.07)
    hair = spec["hair"]
    hair_sh = shade(hair, 0.72)
    hair_hi = shade(hair, 1.22)
    tunic = spec["tunic"]
    tunic_sh = shade(tunic, 0.74)
    tunic_hi = shade(tunic, 1.18)
    accent = spec["accent"]
    accent_sh = shade(accent, 0.78)
    pants = spec["pants"]
    boots = spec["boots"]

    cx = 16
    base_y = 44

    # Boots / Feet (anchored so feet stay planted)
    draw_rect(img, cx - 5, base_y - 3, cx - 2, base_y, boots)
    draw_rect(img, cx + 1, base_y - 3, cx + 4, base_y, boots)
    draw_rect(img, cx - 5, base_y - 3, cx - 3, base_y - 2, shade(boots, 1.25))
    draw_rect(img, cx + 1, base_y - 3, cx + 3, base_y - 2, shade(boots, 1.25))

    # Legs / Skirt
    if spec["female"]:
        draw_rect(img, cx - 6, base_y - 11 + bob, cx + 5, base_y - 3, pants)
        draw_rect(img, cx - 5, base_y - 11 + bob, cx + 2, base_y - 4, shade(pants, 1.15))
        draw_rect(img, cx + 3, base_y - 11 + bob, cx + 5, base_y - 3, shade(pants, 0.78))
    else:
        draw_rect(img, cx - 5, base_y - 10 + bob, cx - 1, base_y - 3, pants)
        draw_rect(img, cx + 1, base_y - 10 + bob, cx + 4, base_y - 3, pants)
        draw_rect(img, cx + 3, base_y - 10 + bob, cx + 4, base_y - 3, shade(pants, 0.8))

    # Torso
    ty0 = base_y - 22 + bob
    ty1 = base_y - 10 + bob
    broad = 1 if spec["prop"] == "hammer" else 0
    draw_rect(img, cx - 6 - broad, ty0, cx + 5 + broad, ty1, tunic)
    draw_rect(img, cx - 5 - broad, ty0, cx + 1, ty1 - 1, tunic_hi)
    draw_rect(img, cx + 3, ty0, cx + 5 + broad, ty1, tunic_sh)

    # Belt / Apron / Cloak accents
    if spec["prop"] in ("mug", "hammer"):
        # Apron front
        draw_rect(img, cx - 4, ty0 + 2, cx + 3, ty1 + 4, accent)
        draw_rect(img, cx + 2, ty0 + 2, cx + 3, ty1 + 4, accent_sh)
        draw_rect(img, cx - 5, ty0 + 6, cx + 4, ty0 + 7, shade(accent, 0.7))
    elif spec["prop"] == "lute":
        # Cloak & gold clasp
        draw_rect(img, cx - 7, ty0, cx - 4, ty1 + 3, shade(tunic, 0.82))
        draw_rect(img, cx - 2, ty0 + 1, cx + 1, ty0 + 2, accent)
        draw_rect(img, cx - 6, ty1 - 2, cx + 5, ty1 - 1, accent_sh)
    elif spec["prop"] == "bow_strap":
        # Fur collar + diagonal strap
        draw_rect(img, cx - 6, ty0 - 1, cx + 5, ty0 + 2, accent)
        draw_rect(img, cx - 5, ty0 - 1, cx + 2, ty0 + 1, shade(accent, 1.15))
        for k in range(8):
            put_px(img, cx - 4 + k, ty0 + 2 + k, (72, 46, 28, 255))
    elif spec["prop"] == "spear":
        # Steel shoulder pauldrons & breastplate trim
        draw_rect(img, cx - 7, ty0 - 1, cx - 4, ty0 + 3, accent)
        draw_rect(img, cx + 3, ty0 - 1, cx + 6, ty0 + 3, accent)
        draw_rect(img, cx - 4, ty0 + 1, cx + 3, ty0 + 6, shade(accent, 0.92))
        draw_rect(img, cx - 6, ty1 - 2, cx + 5, ty1 - 1, (196, 158, 72, 255))
    elif spec["prop"] == "glow_herb":
        # Shawl & herb satchel
        draw_rect(img, cx - 6, ty0, cx + 5, ty0 + 4, accent)
        draw_rect(img, cx - 5, ty0, cx + 1, ty0 + 2, shade(accent, 1.12))
        draw_rect(img, cx + 2, ty1 - 3, cx + 5, ty1 + 1, (132, 92, 54, 255))
    elif spec["prop"] == "cane":
        # Mayor velvet coat & gold chain
        draw_rect(img, cx - 1, ty0 + 1, cx, ty1 + 2, accent)
        draw_rect(img, cx - 4, ty0 + 1, cx + 3, ty0 + 3, accent)
        draw_rect(img, cx - 6, ty1, cx + 5, ty1 + 2, shade(tunic, 0.85))
    elif spec["prop"] == "pack":
        # Traveler crimson scarf
        draw_rect(img, cx - 5, ty0 - 1, cx + 4, ty0 + 2, accent)
        draw_rect(img, cx + 2, ty0 + 2, cx + 4, ty0 + 6 + sway, accent)
        draw_rect(img, cx - 6, ty1 - 2, cx + 5, ty1 - 1, (92, 62, 38, 255))

    # Arms & Hands
    draw_rect(img, cx - 8 - broad, ty0 + 1, cx - 6 - broad, ty1 - 2, tunic_sh)
    draw_rect(img, cx - 8 - broad, ty1 - 2, cx - 6 - broad, ty1, skin)
    draw_rect(img, cx + 5 + broad, ty0 + 1, cx + 7 + broad, ty1 - 2, tunic_sh)
    draw_rect(img, cx + 5 + broad, ty1 - 2, cx + 7 + broad, ty1, skin)

    # Head
    hy0 = ty0 - 12
    hy1 = ty0 - 1
    draw_rect(img, cx - 5, hy0 + 1, cx + 4, hy1, skin)
    draw_rect(img, cx - 4, hy0, cx + 3, hy1, skin)
    # Warm lighting highlight on top-left, shade on right & chin
    draw_rect(img, cx - 4, hy0 + 1, cx, hy0 + 4, skin_hi)
    draw_rect(img, cx + 3, hy0 + 2, cx + 4, hy1 - 1, skin_sh)
    draw_rect(img, cx - 3, hy1, cx + 2, hy1, skin_sh)

    # Rosy cheeks
    cheek = mix(skin, (226, 118, 108, 255), 0.35)
    put_px(img, cx - 4, hy0 + 8, cheek)
    put_px(img, cx + 3, hy0 + 8, cheek)

    # Eyes
    if blink:
        draw_rect(img, cx - 3, hy0 + 7, cx - 2, hy0 + 7, OUTLINE)
        draw_rect(img, cx + 1, hy0 + 7, cx + 2, hy0 + 7, OUTLINE)
    else:
        draw_rect(img, cx - 3, hy0 + 6, cx - 2, hy0 + 7, spec["eyes"])
        draw_rect(img, cx + 1, hy0 + 6, cx + 2, hy0 + 7, spec["eyes"])
        put_px(img, cx - 3, hy0 + 6, (255, 250, 240, 255))
        put_px(img, cx + 1, hy0 + 6, (255, 250, 240, 255))

    # Beard / Mustache
    if spec["beard"] == "full_grey":
        draw_rect(img, cx - 4, hy0 + 8, cx + 3, hy1 + 2, hair)
        draw_rect(img, cx - 3, hy0 + 9, cx + 2, hy1 + 3, hair_sh)
        draw_rect(img, cx - 2, hy0 + 9, cx + 1, hy0 + 10, hair_hi)
    elif spec["beard"] == "stubble_dark":
        draw_rect(img, cx - 4, hy0 + 9, cx + 3, hy1 + 1, hair)
        draw_rect(img, cx - 2, hy0 + 10, cx + 1, hy1 + 1, hair_sh)
    elif spec["beard"] == "mustache_white":
        draw_rect(img, cx - 4, hy0 + 8, cx + 3, hy0 + 10, hair)
        draw_rect(img, cx - 2, hy0 + 10, cx + 1, hy1 + 1, hair_sh)

    # Hair
    hs = spec["hair_style"]
    draw_rect(img, cx - 5, hy0 - 1, cx + 4, hy0 + 3, hair)
    draw_rect(img, cx - 4, hy0 - 2, cx + 3, hy0 + 1, hair_hi)
    draw_rect(img, cx + 2, hy0, cx + 4, hy0 + 3, hair_sh)
    if hs == "braid_bun":
        draw_rect(img, cx - 6, hy0 + 1, cx - 5, hy0 + 7, hair)
        draw_rect(img, cx + 4, hy0 + 1, cx + 5, hy0 + 7, hair_sh)
        draw_rect(img, cx - 2, hy0 - 4, cx + 2, hy0 - 2, hair)
        draw_rect(img, cx + 4, hy0 + 7, cx + 5, hy0 + 12 + sway, hair)
    elif hs == "long_soft":
        draw_rect(img, cx - 6, hy0 + 1, cx - 5, hy0 + 12, hair)
        draw_rect(img, cx + 4, hy0 + 1, cx + 5, hy0 + 12, hair_sh)
    elif hs == "wavy":
        draw_rect(img, cx - 6, hy0 + 1, cx - 5, hy0 + 7, hair)
        draw_rect(img, cx + 4, hy0 + 1, cx + 5, hy0 + 7, hair_sh)
    elif hs == "traveler":
        draw_rect(img, cx - 6, hy0, cx - 5, hy0 + 5, hair)
        draw_rect(img, cx + 4, hy0, cx + 5, hy0 + 5, hair_sh)
        put_px(img, cx - 1, hy0 - 3, hair_hi)
        put_px(img, cx + 1, hy0 - 3, hair)
    elif hs == "elder_sides":
        draw_rect(img, cx - 6, hy0 + 2, cx - 5, hy0 + 6, hair)
        draw_rect(img, cx + 4, hy0 + 2, cx + 5, hy0 + 6, hair_sh)

    # Hats / Headwear
    hat = spec["hat"]
    hc = spec["hat_col"]
    if hat == "ribbon":
        draw_rect(img, cx - 4, hy0 - 2, cx + 3, hy0 - 1, hc)
    elif hat == "bard_cap":
        draw_rect(img, cx - 6, hy0 - 3, cx + 5, hy0 + 1, hc)
        draw_rect(img, cx - 4, hy0 - 5, cx + 3, hy0 - 2, shade(hc, 1.18))
        # Red-gold feather
        draw_rect(img, cx + 3, hy0 - 8, cx + 4, hy0 - 3, (226, 94, 66, 255))
        put_px(img, cx + 5, hy0 - 8 - sway, (246, 186, 86, 255))
    elif hat == "helmet":
        draw_rect(img, cx - 6, hy0 - 3, cx + 5, hy0 + 3, hc)
        draw_rect(img, cx - 4, hy0 - 4, cx + 3, hy0 - 1, shade(hc, 1.2))
        draw_rect(img, cx - 1, hy0 - 7, cx + 1, hy0 - 4, (58, 102, 178, 255))
        put_px(img, cx, hy0 - 8, (238, 194, 88, 255))
    elif hat == "bandana":
        draw_rect(img, cx - 5, hy0 - 1, cx + 4, hy0 + 2, hc)
        draw_rect(img, cx - 4, hy0 - 2, cx + 3, hy0, shade(hc, 1.18))
        put_px(img, cx + 5, hy0 + 1, shade(hc, 0.8))
    elif hat == "flower_hood":
        draw_rect(img, cx - 6, hy0 - 2, cx + 5, hy0 + 2, hc)
        put_px(img, cx - 4, hy0 + 1, (246, 224, 118, 255))
        put_px(img, cx - 3, hy0 + 2, (124, 242, 206, 255))
    elif hat == "mayor_cap":
        draw_rect(img, cx - 6, hy0 - 3, cx + 5, hy0 + 1, hc)
        draw_rect(img, cx - 4, hy0 - 5, cx + 3, hy0 - 2, shade(hc, 1.15))
        draw_rect(img, cx - 5, hy0, cx + 4, hy0 + 1, (226, 186, 84, 255))

    # Handheld Props (give each NPC unmistakable silhouette!)
    prop = spec["prop"]
    if prop == "mug":
        # Glowing warm ale mug in right hand
        mx, my = cx + 6, ty1 - 5
        draw_rect(img, mx, my, mx + 3, my + 4, (156, 98, 52, 255))
        draw_rect(img, mx + 1, my - 1, mx + 2, my, (250, 238, 206, 255))
    elif prop == "lute":
        # Wooden lute across chest/side
        draw_ellipse(img, cx - 5, ty1 - 3, 3.2, 3.8, (186, 124, 62, 255))
        draw_ellipse(img, cx - 5, ty1 - 3, 1.4, 1.4, (78, 46, 24, 255))
        for k in range(7):
            put_px(img, cx - 3 + k, ty1 - 6 - k // 2, (128, 78, 38, 255))
    elif prop == "spear":
        # Tall wooden spear held on right
        sx = cx + 8
        draw_rect(img, sx, hy0 - 6, sx + 1, base_y - 1, (126, 84, 46, 255))
        draw_rect(img, sx - 1, hy0 - 11, sx + 2, hy0 - 6, (206, 214, 226, 255))
        put_px(img, sx, hy0 - 12, (244, 248, 255, 255))
    elif prop == "hammer":
        # Blacksmith forging hammer
        hx = cx + 8
        draw_rect(img, hx, ty0 + 2, hx + 1, ty1 + 4, (132, 86, 46, 255))
        draw_rect(img, hx - 2, ty0 - 2, hx + 3, ty0 + 2, (112, 118, 128, 255))
        draw_rect(img, hx - 1, ty0 - 2, hx + 1, ty0, (168, 176, 188, 255))
    elif prop == "glow_herb":
        # Glowing cyan-emerald forest herb sprig!
        gx, gy = cx + 7, ty0 + 4
        draw_rect(img, gx, gy + 2, gx, gy + 7, (62, 152, 86, 255))
        glow = (128, 248, 214, 255) if frame_idx % 2 == 0 else (168, 255, 232, 255)
        draw_rect(img, gx - 1, gy, gx + 1, gy + 2, glow)
        put_px(img, gx, gy - 1, (226, 255, 246, 255))
    elif prop == "cane":
        # Wooden walking cane with gold knob
        kx = cx + 7
        draw_rect(img, kx, ty1 - 4, kx + 1, base_y - 1, (112, 72, 38, 255))
        draw_rect(img, kx - 1, ty1 - 5, kx + 1, ty1 - 4, (238, 198, 92, 255))

    return add_pixel_outline(img)


def generate_sprite_sheet(npc_id, spec):
    sheet = Image.new("RGBA", (32 * 4, 48), (0, 0, 0, 0))
    for i in range(4):
        frame = render_sprite_frame(spec, i)
        sheet.paste(frame, (i * 32, 0))
    path = os.path.join(OUT_DIR, f"npc_{npc_id}_sheet.png")
    sheet.save(path)
    return path


def generate_portrait(npc_id, spec):
    """Generate an expressive 64x64 pixel-art bust portrait for the HD-2D DialogueUI."""
    img = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    bg = spec["bg"]
    rim = spec["rim"]
    # Warm radial vignette backdrop
    for y in range(64):
        for x in range(64):
            dx = (x - 32) / 34.0
            dy = (y - 28) / 34.0
            d = math.sqrt(dx * dx + dy * dy)
            t = max(0.0, min(1.0, d))
            col = mix(shade(bg, 1.38), shade(bg, 0.58), t)
            # Subtle diagonal warm light beam from top-left
            if x + y < 44:
                col = mix(col, rim, 0.14 * (1.0 - (x + y) / 44.0))
            img.putpixel((x, y), col)

    # Character layer (will get crisp outline before compositing onto bg)
    fg = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    skin = spec["skin"]
    skin_sh = shade(skin, 0.82)
    skin_deep = shade(skin, 0.68)
    skin_hi = shade(skin, 1.09)
    hair = spec["hair"]
    hair_sh = shade(hair, 0.70)
    hair_hi = shade(hair, 1.24)
    tunic = spec["tunic"]
    tunic_sh = shade(tunic, 0.72)
    tunic_hi = shade(tunic, 1.18)
    accent = spec["accent"]
    accent_sh = shade(accent, 0.78)

    cx = 32

    # Back hair for longer styles
    hs = spec["hair_style"]
    if hs in ("long_soft", "braid_bun"):
        draw_ellipse(fg, cx, 36, 17, 18, hair_sh)
    elif hs == "wavy":
        draw_ellipse(fg, cx, 32, 16, 13, hair_sh)

    # Shoulders & Coat (rounded silhouette on both sides)
    draw_ellipse(fg, cx, 60, 24, 17, tunic)
    draw_ellipse(fg, cx - 5, 58, 15, 13, tunic_hi)
    for y in range(43, 64):
        for x in range(cx + 8, cx + 25):
            dx = (x - cx) / 24.0
            dy = (y - 60) / 17.0
            if dx * dx + dy * dy <= 1.0:
                put_px(fg, x, y, tunic_sh)

    # Outfit collar/details
    if spec["prop"] in ("mug", "hammer"):
        draw_rect(fg, cx - 10, 48, cx + 10, 63, accent)
        draw_rect(fg, cx + 5, 48, cx + 10, 63, accent_sh)
        draw_rect(fg, cx - 12, 46, cx - 8, 63, accent)
        draw_rect(fg, cx + 8, 46, cx + 12, 63, accent_sh)
    elif spec["prop"] == "lute":
        draw_ellipse(fg, cx, 50, 14, 7, shade(tunic, 0.85))
        draw_ellipse(fg, cx, 50, 5, 4, accent)
        draw_rect(fg, cx - 1, 52, cx + 1, 63, accent)
    elif spec["prop"] == "bow_strap":
        draw_ellipse(fg, cx, 49, 19, 8, accent)
        draw_ellipse(fg, cx - 3, 47, 13, 5, shade(accent, 1.16))
        for k in range(16):
            draw_rect(fg, cx - 14 + k, 49 + k, cx - 11 + k, 51 + k, (78, 50, 30, 255))
    elif spec["prop"] == "spear":
        draw_ellipse(fg, cx - 17, 53, 8, 7, accent)
        draw_ellipse(fg, cx + 17, 53, 8, 7, shade(accent, 0.82))
        draw_rect(fg, cx - 11, 47, cx + 11, 63, shade(accent, 0.94))
        draw_rect(fg, cx - 4, 48, cx + 4, 63, tunic)
    elif spec["prop"] == "glow_herb":
        draw_ellipse(fg, cx, 52, 18, 9, accent)
        draw_ellipse(fg, cx - 4, 50, 11, 5, shade(accent, 1.14))
        # Glowing herb leaf near shoulder
        draw_ellipse(fg, cx + 15, 52, 4, 5, (124, 246, 212, 255))
        draw_ellipse(fg, cx + 15, 51, 2, 2, (226, 255, 246, 255))
    elif spec["prop"] == "cane":
        draw_rect(fg, cx - 10, 48, cx + 10, 63, shade(tunic, 0.88))
        draw_rect(fg, cx - 3, 48, cx + 3, 63, (238, 230, 212, 255))
        # Gold mayor chain
        for a in range(-10, 11):
            cy_chain = int(53 + 4 * math.cos(a / 10.0 * 1.4))
            draw_rect(fg, cx + a, cy_chain, cx + a + 1, cy_chain + 1, accent)
    elif spec["prop"] == "pack":
        draw_ellipse(fg, cx, 49, 15, 7, accent)
        draw_rect(fg, cx + 6, 49, cx + 12, 63, accent)

    # Neck
    draw_rect(fg, cx - 5, 40, cx + 5, 49, skin_sh)
    draw_rect(fg, cx - 4, 40, cx + 2, 47, skin)

    # Face shape
    draw_ellipse(fg, cx, 29, 13, 15, skin)
    draw_ellipse(fg, cx - 3, 25, 8, 9, skin_hi)
    # Right-side face shading
    for y in range(18, 44):
        for x in range(cx + 6, cx + 14):
            dx = (x - cx) / 13.0
            dy = (y - 29) / 15.0
            if dx * dx + dy * dy <= 1.0:
                put_px(fg, x, y, skin_sh)
    # Chin shadow
    draw_rect(fg, cx - 6, 42, cx + 6, 43, skin_sh)
    # Ears
    draw_ellipse(fg, cx - 13, 31, 2.5, 3.5, skin)
    draw_ellipse(fg, cx + 13, 31, 2.5, 3.5, skin_sh)

    # Blush
    blush = mix(skin, (226, 112, 102, 255), 0.34)
    draw_rect(fg, cx - 10, 33, cx - 7, 34, blush)
    draw_rect(fg, cx + 7, 33, cx + 10, 34, blush)

    # Eyes (expressive pixel eyes)
    for ex in (cx - 6, cx + 4):
        draw_rect(fg, ex, 27, ex + 3, 31, (248, 246, 240, 255))
        draw_rect(fg, ex + 1, 27, ex + 3, 31, spec["eyes"])
        draw_rect(fg, ex + 1, 28, ex + 2, 30, shade(spec["eyes"], 0.55))
        put_px(fg, ex + 1, 27, (255, 255, 255, 255))
        # Upper lash/brow
        draw_rect(fg, ex - 1, 26, ex + 4, 26, OUTLINE)
        draw_rect(fg, ex - 1, 23, ex + 4, 24, hair_sh)

    # Nose
    put_px(fg, cx, 33, skin_sh)
    put_px(fg, cx + 1, 34, skin_deep)

    # Mouth (warm friendly smile or stoic)
    if spec["beard"] == "full_grey":
        draw_ellipse(fg, cx, 40, 11, 8, hair)
        draw_ellipse(fg, cx, 42, 9, 6, hair_sh)
        draw_rect(fg, cx - 6, 36, cx + 6, 38, hair_hi)
        draw_rect(fg, cx - 3, 39, cx + 3, 39, OUTLINE_SOFT)
    elif spec["beard"] == "stubble_dark":
        draw_ellipse(fg, cx, 40, 10, 6, hair)
        draw_rect(fg, cx - 4, 38, cx + 4, 38, (236, 224, 214, 255))
    elif spec["beard"] == "mustache_white":
        draw_ellipse(fg, cx - 4, 37, 6, 2.6, hair)
        draw_ellipse(fg, cx + 4, 37, 6, 2.6, hair)
        draw_ellipse(fg, cx, 42, 6, 4, hair_sh)
        draw_rect(fg, cx - 2, 39, cx + 2, 39, OUTLINE_SOFT)
    else:
        draw_rect(fg, cx - 3, 37, cx + 3, 37, (176, 94, 84, 255))
        put_px(fg, cx - 4, 36, (176, 94, 84, 255))
        put_px(fg, cx + 4, 36, (176, 94, 84, 255))

    # Front Hair / Bangs
    if hs == "elder_sides":
        draw_ellipse(fg, cx - 12, 23, 4, 7, hair)
        draw_ellipse(fg, cx + 12, 23, 4, 7, hair_sh)
    else:
        draw_ellipse(fg, cx, 16, 15, 8, hair)
        draw_ellipse(fg, cx - 4, 14, 9, 5, hair_hi)
        # Side locks
        draw_rect(fg, cx - 14, 18, cx - 11, 30, hair)
        draw_rect(fg, cx + 11, 18, cx + 14, 30, hair_sh)
        # Bangs tufts
        for bx in range(cx - 10, cx + 10, 4):
            draw_rect(fg, bx, 18, bx + 2, 21 + ((bx // 4) % 2), hair)
            put_px(fg, bx, 18, hair_hi)

    if hs == "braid_bun":
        draw_ellipse(fg, cx, 9, 7, 5, hair)
        draw_ellipse(fg, cx - 2, 8, 4, 3, hair_hi)
        draw_rect(fg, cx + 11, 32, cx + 15, 50, hair)
        draw_rect(fg, cx + 13, 34, cx + 15, 50, hair_sh)

    # Headwear
    hat = spec["hat"]
    hc = spec["hat_col"]
    if hat == "ribbon":
        draw_rect(fg, cx - 10, 12, cx + 10, 14, hc)
    elif hat == "bard_cap":
        draw_ellipse(fg, cx, 13, 17, 7, hc)
        draw_ellipse(fg, cx - 3, 10, 11, 5, shade(hc, 1.18))
        # Feather
        for k in range(12):
            draw_rect(fg, cx + 9 + k // 2, 13 - k, cx + 12 + k // 2, 14 - k, (226, 86, 60, 255))
        draw_rect(fg, cx + 14, 2, cx + 17, 5, (248, 198, 92, 255))
    elif hat == "helmet":
        draw_ellipse(fg, cx, 15, 16, 9, hc)
        draw_ellipse(fg, cx - 4, 12, 9, 5, shade(hc, 1.24))
        draw_rect(fg, cx - 15, 18, cx + 15, 22, shade(hc, 0.82))
        draw_rect(fg, cx - 2, 3, cx + 2, 11, (54, 96, 174, 255))
        draw_rect(fg, cx - 1, 2, cx + 1, 5, (244, 202, 94, 255))
    elif hat == "bandana":
        draw_rect(fg, cx - 14, 13, cx + 14, 21, hc)
        draw_rect(fg, cx - 12, 11, cx + 10, 15, shade(hc, 1.2))
        draw_rect(fg, cx + 13, 18, cx + 18, 23, shade(hc, 0.8))
    elif hat == "flower_hood":
        draw_ellipse(fg, cx, 14, 17, 8, hc)
        draw_ellipse(fg, cx - 10, 20, 3, 3, (248, 228, 126, 255))
        draw_ellipse(fg, cx - 7, 22, 2, 2, (124, 244, 208, 255))
    elif hat == "mayor_cap":
        draw_ellipse(fg, cx, 13, 16, 7, hc)
        draw_ellipse(fg, cx - 3, 10, 10, 4, shade(hc, 1.18))
        draw_rect(fg, cx - 14, 17, cx + 14, 19, (228, 186, 86, 255))

    # Add warm rim light edge along left contour of fg
    fg_outlined = add_pixel_outline(fg, OUTLINE)
    # Composite onto background
    img.alpha_composite(fg_outlined)

    # Inner dark subtle bevel border (2px) so portrait sits nicely inside dialogue frame
    draw = ImageDraw.Draw(img)
    draw.rectangle([0, 0, 63, 63], outline=(48, 32, 22, 255))
    draw.rectangle([1, 1, 62, 62], outline=(98, 72, 42, 180))

    path = os.path.join(OUT_DIR, f"portrait_{npc_id}.png")
    img.save(path)
    return path


def generate_utility_sprites():
    # 1. Soft elliptical ground shadow (32x16)
    sh = Image.new("RGBA", (32, 16), (0, 0, 0, 0))
    for y in range(16):
        for x in range(32):
            dx = (x - 15.5) / 13.0
            dy = (y - 7.5) / 6.0
            d = dx * dx + dy * dy
            if d <= 1.0:
                alpha = int(145 * ((1.0 - d) ** 1.25))
                sh.putpixel((x, y), (16, 10, 8, alpha))
    sh.save(os.path.join(OUT_DIR, "npc_shadow.png"))

    # 2. Pixel speech bubble icon (24x24) for overhead marker
    bub = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    draw_rect(bub, 3, 3, 20, 15, (252, 242, 218, 255))
    draw_rect(bub, 4, 2, 19, 16, (252, 242, 218, 255))
    draw_rect(bub, 9, 17, 13, 18, (252, 242, 218, 255))
    draw_rect(bub, 10, 19, 11, 20, (252, 242, 218, 255))
    # Golden inner highlight + three warm brown dots
    draw_rect(bub, 4, 14, 19, 15, (226, 204, 164, 255))
    for dx in (7, 11, 15):
        draw_rect(bub, dx, 8, dx + 1, 10, (92, 58, 34, 255))
    bub = add_pixel_outline(bub, (52, 34, 22, 255))
    bub.save(os.path.join(OUT_DIR, "icon_speech_bubble.png"))

    # 3. Golden quest/unvisited exclamation badge (16x20)
    ex = Image.new("RGBA", (16, 20), (0, 0, 0, 0))
    draw_rect(ex, 6, 3, 9, 11, (255, 214, 88, 255))
    draw_rect(ex, 6, 3, 7, 10, (255, 242, 164, 255))
    draw_rect(ex, 6, 14, 9, 16, (255, 214, 88, 255))
    ex = add_pixel_outline(ex, (64, 38, 16, 255))
    ex.save(os.path.join(OUT_DIR, "icon_quest_mark.png"))


def main():
    for npc_id, spec in NPC_SPECS.items():
        s_path = generate_sprite_sheet(npc_id, spec)
        p_path = generate_portrait(npc_id, spec)
        print(f"Generated {npc_id}: {os.path.basename(s_path)}, {os.path.basename(p_path)}")
    generate_utility_sprites()
    print("All NPC pixel assets generated successfully.")


if __name__ == "__main__":
    main()
