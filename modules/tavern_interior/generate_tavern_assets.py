"""
100% Original Pixel-Art Texture Generator for Stage 2 Tavern Interior & Stage 3 Town Test Square.
Generates seamless, warm HD-2D pixel-art textures designed for nearest-neighbor filtering in Godot 4.
"""
import os
import math
import random
from PIL import Image, ImageDraw

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
TAVERN_OUT = os.path.join(BASE_DIR, "assets")
TOWN_OUT = os.path.normpath(os.path.join(BASE_DIR, "..", "town_npcs", "assets"))
os.makedirs(TAVERN_OUT, exist_ok=True)
os.makedirs(TOWN_OUT, exist_ok=True)


def clamp(v, lo=0, hi=255):
    return max(lo, min(hi, int(v)))


def jitter(col, rng, amt=10):
    d = rng.randint(-amt, amt)
    return (clamp(col[0] + d), clamp(col[1] + d), clamp(col[2] + d), 255)


def gen_wood_floor():
    """64x64 seamless warm oak wooden floorboards."""
    rng = random.Random(101)
    img = Image.new("RGBA", (64, 64))
    plank_h = 8
    base_tones = [
        (124, 78, 44),
        (114, 70, 40),
        (132, 86, 50),
        (118, 74, 42),
    ]
    for row in range(8):
        y0 = row * plank_h
        seam_x = (row * 23 + 11) % 64
        base = base_tones[row % len(base_tones)]
        for y in range(y0, y0 + plank_h):
            for x in range(64):
                if y == y0:
                    col = (54, 32, 18, 255)
                elif y == y0 + 1:
                    col = (clamp(base[0] + 16), clamp(base[1] + 12), clamp(base[2] + 8), 255)
                elif y == y0 + plank_h - 1:
                    col = (clamp(base[0] - 18), clamp(base[1] - 14), clamp(base[2] - 10), 255)
                else:
                    grain = int(6 * math.sin((x + row * 7) * 0.25)) + rng.randint(-5, 5)
                    col = (clamp(base[0] + grain), clamp(base[1] + grain), clamp(base[2] + grain // 2), 255)
                if x == seam_x:
                    col = (52, 30, 16, 255)
                elif (x == (seam_x + 1) % 64 or x == (seam_x - 1) % 64) and y in (y0 + 2, y0 + 5):
                    col = (44, 28, 20, 255)  # wood nail
                img.putpixel((x, y), col)
    img.save(os.path.join(TAVERN_OUT, "wood_floor.png"))


def gen_tavern_wall():
    """64x64 warm timber-framed plaster & lower wood wainscot wall."""
    rng = random.Random(102)
    img = Image.new("RGBA", (64, 64))
    for y in range(64):
        for x in range(64):
            if y >= 40:
                # Lower dark oak wainscot paneling
                col = jitter((98, 60, 34), rng, 5)
                if y == 40 or y == 41:
                    col = (64, 38, 22, 255)
                elif x % 8 == 0:
                    col = (66, 40, 22, 255)
                elif x % 8 == 1:
                    col = (118, 76, 44, 255)
            else:
                # Warm cream-amber plaster upper wall
                col = jitter((206, 182, 144), rng, 6)
                if y < 5:
                    col = jitter((82, 50, 28), rng, 4)  # top beam
                elif x < 4 or x >= 60:
                    col = jitter((86, 52, 30), rng, 4)  # vertical timber post
                elif abs(x - 32) <= 1 and y >= 5:
                    col = jitter((92, 58, 34), rng, 4)
            img.putpixel((x, y), col)
    img.save(os.path.join(TAVERN_OUT, "tavern_wall.png"))


def gen_stone_hearth():
    """64x64 cozy stacked cobblestone hearth texture."""
    rng = random.Random(103)
    img = Image.new("RGBA", (64, 64), (56, 48, 44, 255))
    draw = ImageDraw.Draw(img)
    rows = 8
    rh = 8
    for r in range(rows):
        y0 = r * rh
        offset = (r % 2) * 8
        for c in range(-1, 5):
            x0 = c * 16 + offset
            shade = rng.randint(-14, 14)
            base = (clamp(112 + shade), clamp(100 + shade), clamp(92 + shade), 255)
            hi = (clamp(base[0] + 20), clamp(base[1] + 18), clamp(base[2] + 14), 255)
            lo = (clamp(base[0] - 24), clamp(base[1] - 22), clamp(base[2] - 20), 255)
            draw.rectangle([x0 + 1, y0 + 1, x0 + 14, y0 + rh - 2], fill=base)
            draw.line([x0 + 1, y0 + 1, x0 + 14, y0 + 1], fill=hi)
            draw.line([x0 + 1, y0 + rh - 2, x0 + 14, y0 + rh - 2], fill=lo)
    img.save(os.path.join(TAVERN_OUT, "stone_hearth.png"))


def gen_red_carpet():
    """64x64 ornate crimson-and-gold woven tavern rug."""
    rng = random.Random(104)
    img = Image.new("RGBA", (64, 64))
    for y in range(64):
        for x in range(64):
            edge = min(x, 63 - x, y, 63 - y)
            if edge in (0, 1):
                col = (94, 22, 24, 255)
            elif edge in (2, 3, 6):
                col = (218, 172, 74, 255)
            elif edge in (4, 5):
                col = (128, 30, 34, 255)
            else:
                col = jitter((152, 36, 40), rng, 5)
                # Subtle diamond weave
                if (x + y) % 12 == 0 or (x - y) % 12 == 0:
                    col = (176, 56, 50, 255)
                if ((x % 16) in (7, 8) and (y % 16) in (7, 8)):
                    col = (224, 178, 82, 255)
            img.putpixel((x, y), col)
    img.save(os.path.join(TAVERN_OUT, "red_carpet.png"))


def gen_wood_bar():
    """64x64 rich dark polished tavern bar counter wood."""
    rng = random.Random(105)
    img = Image.new("RGBA", (64, 64))
    for y in range(64):
        for x in range(64):
            col = jitter((92, 54, 30), rng, 4)
            if y < 6:
                col = jitter((134, 84, 46), rng, 4)  # counter lip highlight
            elif y == 6:
                col = (52, 28, 16, 255)
            elif x % 16 in (0, 15) and y > 8 and y < 58:
                col = (58, 32, 18, 255)
            elif x % 16 == 2 and y > 10 and y < 56:
                col = (112, 68, 38, 255)
            elif y >= 58:
                col = (64, 38, 22, 255)
            img.putpixel((x, y), col)
    img.save(os.path.join(TAVERN_OUT, "wood_bar.png"))


def gen_barrel_side():
    """32x32 oak barrel staves with iron bands."""
    rng = random.Random(106)
    img = Image.new("RGBA", (32, 32))
    for y in range(32):
        for x in range(32):
            if y in (6, 7, 24, 25):
                col = jitter((68, 72, 78), rng, 5)
                if y in (6, 24):
                    col = (98, 104, 112, 255)
            else:
                col = jitter((126, 80, 44), rng, 5)
                if x % 4 == 0:
                    col = (74, 44, 24, 255)
            img.putpixel((x, y), col)
    img.save(os.path.join(TAVERN_OUT, "barrel_side.png"))


def gen_bottle_shelf():
    """64x64 pixel-art tavern backbar shelf packed with colorful bottles & mugs."""
    img = Image.new("RGBA", (64, 64), (58, 34, 20, 255))
    draw = ImageDraw.Draw(img)
    # 3 wooden shelf tiers
    for sy in (20, 40, 60):
        draw.rectangle([0, sy, 63, sy + 3], fill=(116, 72, 38, 255))
        draw.line([0, sy, 63, sy], fill=(148, 98, 54, 255))
        draw.line([0, sy + 3, 63, sy + 3], fill=(42, 24, 14, 255))

    bottle_colors = [
        (196, 134, 44, 255),   # amber ale
        (68, 146, 86, 255),    # emerald cider
        (168, 48, 58, 255),    # ruby wine
        (82, 132, 178, 255),   # blue tonic
        (216, 168, 72, 255),   # honey mead
    ]
    rng = random.Random(107)
    for tier_y in (20, 40, 60):
        x = 3
        while x < 58:
            bw = rng.choice([4, 5, 6])
            bh = rng.choice([9, 11, 13])
            col = rng.choice(bottle_colors)
            hi = (clamp(col[0] + 45), clamp(col[1] + 45), clamp(col[2] + 45), 255)
            # Bottle body
            draw.rectangle([x, tier_y - bh, x + bw, tier_y - 1], fill=col)
            # Bottle neck
            draw.rectangle([x + bw // 2 - 1, tier_y - bh - 3, x + bw // 2, tier_y - bh], fill=col)
            # Cork
            draw.rectangle([x + bw // 2 - 1, tier_y - bh - 4, x + bw // 2, tier_y - bh - 4], fill=(198, 158, 108, 255))
            # Specular highlight
            draw.line([x + 1, tier_y - bh + 1, x + 1, tier_y - 3], fill=hi)
            x += bw + rng.choice([2, 3])
    img.save(os.path.join(TAVERN_OUT, "bottle_shelf.png"))


def gen_tavern_door():
    """48x64 heavy arched studded wooden tavern exit door."""
    rng = random.Random(108)
    img = Image.new("RGBA", (48, 64), (62, 36, 20, 255))
    draw = ImageDraw.Draw(img)
    # Door frame
    draw.rectangle([0, 0, 47, 63], fill=(74, 44, 24, 255))
    draw.rectangle([4, 4, 43, 63], fill=(112, 68, 36, 255))
    # Vertical planks
    for x in range(4, 44):
        for y in range(4, 64):
            col = jitter((112, 68, 36), rng, 5)
            if (x - 4) % 8 == 0:
                col = (58, 34, 18, 255)
            img.putpixel((x, y), col)
    # Iron hinge straps
    for hy in (16, 46):
        draw.rectangle([4, hy, 22, hy + 3], fill=(56, 58, 66, 255))
        draw.line([4, hy, 22, hy], fill=(92, 96, 106, 255))
    # Warm brass handle ring
    draw.rectangle([34, 34, 39, 39], fill=(224, 180, 74, 255))
    draw.rectangle([36, 36, 37, 37], fill=(112, 68, 36, 255))
    # Small warm lit transom window at top
    draw.rectangle([14, 9, 33, 18], fill=(246, 198, 112, 255))
    draw.line([23, 9, 23, 18], fill=(68, 40, 22, 255))
    draw.line([14, 13, 33, 13], fill=(68, 40, 22, 255))
    img.save(os.path.join(TAVERN_OUT, "tavern_door.png"))


def gen_warm_window():
    """48x48 leaded glass window glowing softly with golden twilight."""
    img = Image.new("RGBA", (48, 48), (68, 40, 22, 255))
    draw = ImageDraw.Draw(img)
    for y in range(4, 44):
        t = (y - 4) / 40.0
        col = (
            clamp(250 - 40 * t),
            clamp(198 - 55 * t),
            clamp(112 - 20 * t),
            255,
        )
        draw.line([4, y, 43, y], fill=col)
    # Wooden mullions
    draw.rectangle([22, 4, 25, 43], fill=(74, 44, 24, 255))
    draw.rectangle([4, 22, 43, 25], fill=(74, 44, 24, 255))
    draw.rectangle([0, 0, 47, 47], outline=(54, 30, 16, 255), width=4)
    img.save(os.path.join(TAVERN_OUT, "window_warm.png"))


def gen_flame_sheet():
    """64x16 (4 frames of 16x16) cozy animated hearth pixel flame."""
    sheet = Image.new("RGBA", (64, 16), (0, 0, 0, 0))
    for f in range(4):
        ox = f * 16
        shift = (-1, 0, 1, 0)[f]
        for y in range(16):
            for x in range(16):
                dx = (x - 7.5 - shift * (1.0 - y / 16.0)) / (6.0 * (0.35 + 0.65 * (y / 15.0)))
                dy = (y - 11.0) / 8.5
                d = dx * dx + dy * dy * 0.75
                if d < 0.35:
                    col = (255, 248, 198, 255)
                elif d < 0.72:
                    col = (255, 178, 56, 255)
                elif d < 1.05:
                    col = (232, 92, 34, 230)
                else:
                    continue
                sheet.putpixel((ox + x, y), col)
    sheet.save(os.path.join(TAVERN_OUT, "hearth_flame_sheet.png"))


def gen_spark_pixel():
    """8x8 glowing ember particle sprite."""
    img = Image.new("RGBA", (8, 8), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    draw.rectangle([2, 2, 5, 5], fill=(255, 198, 84, 255))
    draw.rectangle([3, 3, 4, 4], fill=(255, 250, 210, 255))
    img.save(os.path.join(TAVERN_OUT, "spark_pixel.png"))


def gen_town_textures():
    """Original HD-2D outdoor town square textures for Stage 3 verification scene."""
    rng = random.Random(201)
    # 1. Warm Cobblestone plaza
    cob = Image.new("RGBA", (64, 64), (104, 96, 86, 255))
    draw = ImageDraw.Draw(cob)
    for r in range(8):
        y0 = r * 8
        off = (r % 2) * 6
        for c in range(-1, 6):
            x0 = c * 12 + off
            v = rng.randint(-12, 12)
            col = (clamp(162 + v), clamp(148 + v), clamp(128 + v), 255)
            hi = (clamp(col[0] + 18), clamp(col[1] + 16), clamp(col[2] + 12), 255)
            draw.rectangle([x0 + 1, y0 + 1, x0 + 10, y0 + 6], fill=col)
            draw.line([x0 + 1, y0 + 1, x0 + 10, y0 + 1], fill=hi)
    cob.save(os.path.join(TOWN_OUT, "town_cobble.png"))

    # 2. Lush sunlit meadow grass
    gr = Image.new("RGBA", (64, 64))
    for y in range(64):
        for x in range(64):
            col = jitter((86, 134, 68), rng, 8)
            if (x * 7 + y * 13) % 29 == 0:
                col = (118, 166, 84, 255)
            elif (x * 11 + y * 5) % 37 == 0:
                col = (64, 108, 54, 255)
            gr.putpixel((x, y), col)
    gr.save(os.path.join(TOWN_OUT, "town_grass.png"))

    # 3. Shimmering brook water
    wt = Image.new("RGBA", (64, 64))
    for y in range(64):
        for x in range(64):
            wave = int(10 * math.sin(x * 0.25 + y * 0.15))
            col = (clamp(58 + wave), clamp(134 + wave), clamp(162 + wave), 225)
            if (x + y * 2) % 23 == 0 and y % 4 == 0:
                col = (182, 232, 242, 235)
            wt.putpixel((x, y), col)
    wt.save(os.path.join(TOWN_OUT, "town_water.png"))

    # 4. Warm roof tiles
    rf = Image.new("RGBA", (64, 64), (112, 48, 38, 255))
    draw = ImageDraw.Draw(rf)
    for r in range(8):
        y0 = r * 8
        off = (r % 2) * 4
        for c in range(-1, 9):
            x0 = c * 8 + off
            v = rng.randint(-10, 10)
            col = (clamp(158 + v), clamp(72 + v // 2), clamp(54 + v // 2), 255)
            draw.rectangle([x0 + 1, y0 + 1, x0 + 6, y0 + 6], fill=col)
            draw.line([x0 + 1, y0 + 1, x0 + 6, y0 + 1], fill=(clamp(col[0] + 22), clamp(col[1] + 16), clamp(col[2] + 12), 255))
    rf.save(os.path.join(TOWN_OUT, "town_roof.png"))


def main():
    gen_wood_floor()
    gen_tavern_wall()
    gen_stone_hearth()
    gen_red_carpet()
    gen_wood_bar()
    gen_barrel_side()
    gen_bottle_shelf()
    gen_tavern_door()
    gen_warm_window()
    gen_flame_sheet()
    gen_spark_pixel()
    gen_town_textures()
    print("All tavern & town pixel textures generated successfully.")


if __name__ == "__main__":
    main()
