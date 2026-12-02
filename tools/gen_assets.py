#!/usr/bin/env python3
"""Generate the original pixel-art assets for Gem Cultivation.

The reference sheets under assets/source are concept art; this script produces
the actual runtime tilesets, character sprite sheets, props, effects and UI
textures in a single cohesive cultivation-fantasy palette. Output is fully
deterministic (no RNG), written to assets/generated/.
"""

import os
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "generated")
T = 16

O = (26, 29, 34, 255)
CLEAR = (0, 0, 0, 0)

GRASS = [(74, 124, 58), (96, 150, 72), (60, 104, 46), (108, 162, 84)]
DIRT = [(138, 106, 68), (116, 88, 56), (158, 126, 86), (100, 76, 50)]
SAND = [(201, 176, 120), (184, 158, 104), (216, 194, 140)]
WATER = [(58, 110, 165), (76, 138, 194), (42, 86, 138), (98, 162, 208)]
STONE = [(122, 127, 134), (98, 103, 112), (146, 152, 160), (78, 82, 90)]
WOOD = [(122, 82, 48), (96, 62, 36), (146, 104, 62), (74, 48, 28)]
LEAF = [(63, 122, 63), (47, 92, 47), (87, 146, 79), (34, 70, 36), (110, 168, 96)]
JADE = [(79, 208, 160), (143, 240, 200), (42, 154, 112), (200, 255, 232)]
FLOWER = [(232, 110, 130, 255), (240, 176, 92, 255), (196, 132, 224, 255),
          (240, 232, 160, 255), (232, 92, 92, 255)]

PARCH = [(232, 220, 192), (214, 200, 168), (196, 180, 146), (168, 150, 116)]
INK = (44, 44, 52, 255)
GOLD = (224, 184, 96, 255)
ACCENT = (79, 208, 160, 255)


def img(w, h):
    return Image.new("RGBA", (w, h), CLEAR)


def px(im, x, y, c):
    if c is None:
        return
    if 0 <= x < im.width and 0 <= y < im.height:
        if len(c) == 3:
            c = (c[0], c[1], c[2], 255)
        if c[3] == 255:
            im.putpixel((x, y), c)
        else:
            r, g, b, a = im.getpixel((x, y))
            na = c[3] + a * (255 - c[3]) // 255
            if na == 0:
                im.putpixel((x, y), (0, 0, 0, 0))
            else:
                nr = (c[0] * c[3] + r * a * (255 - c[3]) // 255) // na
                ng = (c[1] * c[3] + g * a * (255 - c[3]) // 255) // na
                nb = (c[2] * c[3] + b * a * (255 - c[3]) // 255) // na
                im.putpixel((x, y), (nr, ng, nb, na))


def rect(im, x0, y0, x1, y1, c):
    for y in range(min(y0, y1), max(y0, y1) + 1):
        for x in range(min(x0, x1), max(x0, x1) + 1):
            px(im, x, y, c)


def ellipse(im, cx, cy, rx, ry, c):
    for y in range(cy - ry, cy + ry + 1):
        for x in range(cx - rx, cx + rx + 1):
            dx = (x - cx) / max(rx, 1)
            dy = (y - cy) / max(ry, 1)
            if dx * dx + dy * dy <= 1.0:
                px(im, x, y, c)


def outline(im, color=O):
    """Add a 1px outline around the opaque silhouette."""
    w, h = im.width, im.height
    mask = [[im.getpixel((x, y))[3] > 24 for x in range(w)] for y in range(h)]
    spots = []
    for y in range(h):
        for x in range(w):
            if mask[y][x]:
                continue
            near = False
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and mask[ny][nx]:
                        near = True
            if near:
                spots.append((x, y))
    for x, y in spots:
        im.putpixel((x, y), color)


def h32(x, y, s=0):
    n = (x * 374761393 + y * 668265263 + s * 69069) & 0xFFFFFFFF
    n = (n ^ (n >> 13)) * 1274126177 & 0xFFFFFFFF
    return (n ^ (n >> 16)) & 0xFFFF


def tile_grass(im, ox, seed):
    base = GRASS[0]
    for y in range(T):
        for x in range(T):
            r = h32(x, y, seed) % 100
            c = base
            if r < 26:
                c = GRASS[1]
            elif r < 42:
                c = GRASS[2]
            elif r < 50:
                c = GRASS[3]
            px(im, ox + x, y, c)
    for i in range(3):
        gx = h32(i, seed, 1) % (T - 2) + 1
        gy = h32(i, seed, 2) % (T - 2) + 1
        px(im, ox + gx, gy, GRASS[2])
        px(im, ox + gx, gy - 1, GRASS[1])


def tile_dirt(im, ox, seed, cols=DIRT):
    for y in range(T):
        for x in range(T):
            r = h32(x, y, seed) % 100
            c = cols[0] if r < 60 else (cols[1] if r < 82 else cols[2])
            px(im, ox + x, y, c)


def tile_path(im, ox, seed):
    tile_dirt(im, ox, seed, [(150, 142, 126), (128, 120, 106), (170, 162, 146)])
    for i in range(5):
        gx = h32(i, seed, 5) % (T - 3) + 1
        gy = h32(i, seed, 6) % (T - 3) + 1
        px(im, ox + gx, gy, (110, 104, 92))
        px(im, ox + gx + 1, gy, (172, 164, 148))


def tile_sand(im, ox, seed):
    for y in range(T):
        for x in range(T):
            r = h32(x, y, seed) % 100
            c = SAND[0] if r < 66 else (SAND[1] if r < 88 else SAND[2])
            px(im, ox + x, y, c)


def tile_water(im, ox, seed, deep=False):
    cols = WATER[2:] if deep else WATER[:2]
    for y in range(T):
        for x in range(T):
            r = h32(x, y, seed) % 100
            c = cols[0] if r < 62 else cols[1]
            px(im, ox + x, y, c)
    for i in range(2):
        gy = h32(i, seed, 3) % T
        gx = h32(i, seed, 4) % (T - 4)
        rect(im, ox + gx, gy, ox + gx + 2, gy, (140, 196, 232))
    if not deep:
        rect(im, ox, 0, ox + T - 1, 0, (46, 92, 146))


def tile_rock(im, ox, seed):
    tile_dirt(im, ox, seed, [(110, 108, 112), (92, 90, 96), (128, 126, 132)])
    for i in range(3):
        gx = h32(i, seed, 7) % (T - 4) + 1
        gy = h32(i, seed, 8) % (T - 4) + 1
        rect(im, ox + gx, gy, ox + gx + 1, gy + 1, (74, 72, 78))
        px(im, ox + gx, gy, (150, 150, 156))


def tile_cliff_top(im, ox, seed):
    tile_grass(im, ox, seed + 3)
    rect(im, ox, 0, ox + T - 1, 1, O)
    rect(im, ox, 2, ox + T - 1, 3, STONE[0])


def tile_cliff_face(im, ox, seed):
    tile_dirt(im, ox, seed, [(96, 94, 100), (78, 76, 82), (112, 110, 116)])
    for y in range(0, T, 4):
        rect(im, ox, y, ox + T - 1, y, (60, 58, 64))
        off = (y // 4) % 2 * 3
        rect(im, ox + off + 2, y + 1, ox + off + 2, y + 3, (60, 58, 64))


def tile_stone_floor(im, ox, seed):
    for y in range(T):
        for x in range(T):
            r = h32(x, y, seed) % 100
            c = (118, 116, 112) if r < 70 else (100, 98, 96)
            px(im, ox + x, y, c)
    for x in range(0, T, 5):
        rect(im, ox + x, 0, ox + x, T - 1, (84, 82, 80))
    for y in range(0, T, 5):
        rect(im, ox, y, ox + T - 1, y, (84, 82, 80))


def tile_bridge(im, ox, seed):
    rect(im, ox, 0, ox + T - 1, T - 1, WOOD[1])
    for i in range(0, T, 3):
        rect(im, ox + i, 0, ox + i + 1, T - 1, WOOD[0])
    rect(im, ox, 0, ox + T - 1, 1, WOOD[2])
    rect(im, ox, T - 2, ox + T - 1, T - 1, WOOD[2])


def tile_flowers(im, ox, seed):
    tile_grass(im, ox, seed + 11)
    for i in range(6):
        gx = h32(i, seed, 12) % (T - 2) + 1
        gy = h32(i, seed, 13) % (T - 2) + 1
        c = FLOWER[h32(i, seed, 14) % len(FLOWER)]
        px(im, ox + gx, gy, c)
        px(im, ox + gx, gy + 1, (70, 120, 60))
        px(im, ox + gx - 1, gy, (255, 255, 255, 120))
        px(im, ox + gx + 1, gy, (255, 255, 255, 120))


def tile_jade(im, ox, seed):
    tile_grass(im, ox, seed + 5)
    for i in range(4):
        gx = h32(i, seed, 15) % (T - 4) + 2
        gy = h32(i, seed, 16) % (T - 4) + 2
        px(im, ox + gx, gy, JADE[1])
        px(im, ox + gx + 1, gy, JADE[0])
        px(im, ox + gx, gy + 1, JADE[2])
        px(im, ox + gx + 1, gy + 1, JADE[3])


TERRAIN = [
    ("grass", lambda im, ox, s: tile_grass(im, ox, 1)),
    ("grass2", lambda im, ox, s: tile_grass(im, ox, 2)),
    ("grass_flowers", tile_flowers),
    ("dirt", lambda im, ox, s: tile_dirt(im, ox, 3)),
    ("path", tile_path),
    ("sand", tile_sand),
    ("water", lambda im, ox, s: tile_water(im, ox, 6, False)),
    ("water_deep", lambda im, ox, s: tile_water(im, ox, 7, True)),
    ("rock", tile_rock),
    ("cliff_top", tile_cliff_top),
    ("cliff_face", tile_cliff_face),
    ("stone_floor", tile_stone_floor),
    ("bridge", tile_bridge),
    ("jade_grass", tile_jade),
]


def gen_terrain():
    im = img(T * len(TERRAIN), T)
    for i, (_, fn) in enumerate(TERRAIN):
        fn(im, i * T, i + 1)
    im.save(os.path.join(OUT, "terrain.png"))


def char_sheet(pal):
    """Return a 6x4 sheet: rows down,left,right,up; cols idle0,walk1,idle2,walk3,bow,cast."""
    frames = 6
    im = img(T * frames, 24 * 4)
    order = ["down", "left", "right", "up"]
    for r, d in enumerate(order):
        for f in range(frames):
            cell = img(T, 24)
            draw_character(cell, pal, d, f)
            im.alpha_composite(cell, (f * T, r * 24))
    return im


def draw_character(im, pal, d, f):
    skin = pal["skin"]
    skin_s = tuple(max(0, c - 26) for c in skin[:3]) + (255,)
    hair = pal["hair"]
    hair_h = pal.get("hair_hi", tuple(min(255, c + 24) for c in hair[:3]) + (255,))
    robe = pal["robe"]
    robe_d = tuple(max(0, int(c * 0.74)) for c in robe[:3]) + (255,)
    robe_l = tuple(min(255, int(c * 1.16)) for c in robe[:3]) + (255,)
    trim = pal["trim"]
    belt = pal["belt"]
    boot = (74, 58, 44, 255)

    moving = f in (1, 3)
    step_up = moving and f == 1
    lx, rx = 4, 9
    if d == "left":
        lx, rx = 5, 8
    if d == "right":
        lx, rx = 6, 9
    leg_off = 0
    if f == 1:
        leg_off = 1
    elif f == 3:
        leg_off = -1
    rect(im, lx, 16, lx + 1, 20 - (1 if step_up else 0), boot if d in ("up",) else robe_d)
    rect(im, rx, 16, rx + 1, 20 + (0 if step_up else 0), boot if d in ("up",) else robe_d)
    rect(im, lx, 20, lx + 1, 21, boot)
    rect(im, rx, 20, rx + 1, 21, boot)

    top_hw, bot_hw = 3, 5
    for y in range(9, 19):
        t = (y - 9) / 9.0
        hw = int(top_hw + (bot_hw - top_hw) * t)
        if d in ("left", "right"):
            hw = max(2, hw - 1)
        rect(im, 8 - hw, y, 8 + hw - 1, y, robe)
    for y in range(9, 19):
        t = (y - 9) / 9.0
        hw = int(top_hw + (bot_hw - top_hw) * t)
        if d in ("left", "right"):
            hw = max(2, hw - 1)
        px(im, 8 - hw, y, robe_d)
        px(im, 8 + hw - 1, y, robe_d)
    rect(im, 8, 10, 8, 17, robe_l if d != "up" else robe_d)
    rect(im, 8 - bot_hw, 18, 8 + bot_hw - 1, 18, trim)
    rect(im, 8 - (top_hw + 1), 13, 8 + top_hw, 13, belt)
    px(im, 8, 13, trim)

    arm_y0, arm_y1 = 10, 15
    if d == "up":
        rect(im, 3, arm_y0, 4, arm_y1, robe_d)
        rect(im, 11, arm_y0, 12, arm_y1, robe_d)
    elif d == "left":
        rect(im, 11, arm_y0, 12, arm_y1, robe)
        px(im, 11, arm_y1, skin)
    elif d == "right":
        rect(im, 3, arm_y0, 4, arm_y1, robe)
        px(im, 4, arm_y1, skin)
    else:
        rect(im, 3, arm_y0, 4, arm_y1, robe)
        rect(im, 11, arm_y0, 12, arm_y1, robe)
        px(im, 4, arm_y1, skin)
        px(im, 11, arm_y1, skin)
    if f == 1:
        px(im, 3, arm_y1 + 1, skin)
    if f == 3:
        px(im, 12, arm_y1 + 1, skin)

    rect(im, 5, 3, 10, 8, skin)
    px(im, 5, 3, skin_s)
    px(im, 10, 3, skin_s)
    px(im, 5, 8, skin_s)
    px(im, 10, 8, skin_s)
    rect(im, 5, 2, 10, 4, hair)
    if d == "up":
        rect(im, 5, 5, 10, 7, hair)
        rect(im, 5, 8, 10, 8, hair)
    else:
        px(im, 5, 5, hair)
        px(im, 10, 5, hair)
        rect(im, 5, 2, 10, 3, hair_h)
    if d == "down":
        px(im, 6, 6, INK)
        px(im, 9, 6, INK)
        px(im, 7, 7, skin_s)
    elif d == "left":
        px(im, 6, 6, INK)
        rect(im, 9, 4, 10, 7, hair)
        px(im, 7, 8, skin_s)
    elif d == "right":
        px(im, 9, 6, INK)
        rect(im, 5, 4, 6, 7, hair)
        px(im, 8, 8, skin_s)
    rect(im, 6, 9, 9, 9, trim)

    outline(im, O)


PAL_PLAYER = {
    "skin": (232, 196, 156, 255),
    "hair": (42, 38, 50, 255),
    "robe": (224, 230, 236, 255),
    "trim": (79, 208, 160, 255),
    "belt": (150, 110, 70, 255),
}
PAL_VILLAGER = {
    "skin": (226, 188, 148, 255),
    "hair": (92, 64, 40, 255),
    "robe": (170, 148, 92, 255),
    "trim": (176, 92, 72, 255),
    "belt": (110, 82, 52, 255),
}
PAL_ELDER = {
    "skin": (222, 190, 158, 255),
    "hair": (228, 228, 224, 255),
    "hair_hi": (255, 255, 255, 255),
    "robe": (116, 126, 158, 255),
    "trim": (224, 184, 96, 255),
    "belt": (86, 70, 52, 255),
}
PAL_CULTIVATOR = {
    "skin": (228, 190, 150, 255),
    "hair": (30, 34, 44, 255),
    "robe": (70, 96, 120, 255),
    "trim": (150, 120, 224, 255),
    "belt": (60, 52, 44, 255),
}


def gen_characters():
    os.makedirs(os.path.join(OUT, "characters"), exist_ok=True)
    for name, pal in (("player", PAL_PLAYER), ("villager", PAL_VILLAGER),
                      ("elder", PAL_ELDER), ("cultivator", PAL_CULTIVATOR)):
        char_sheet(pal).save(os.path.join(OUT, "characters", name + ".png"))


def prop_tree(seed, autumn=False):
    im = img(32, 48)
    trunk = WOOD[1]
    rect(im, 14, 32, 18, 46, trunk)
    rect(im, 14, 32, 15, 45, WOOD[2])
    rect(im, 18, 32, 18, 45, WOOD[3])
    rect(im, 12, 45, 20, 47, WOOD[3])
    canopy_cols = LEAF
    ellipses = [(9, 18, 9, 8), (22, 18, 9, 8), (15, 11, 11, 8), (15, 22, 12, 7)]
    for i, (cx, cy, rx, ry) in enumerate(ellipses):
        base = canopy_cols[i % 3]
        ellipse(im, cx, cy, rx, ry, base)
    for i in range(30):
        gx = 4 + h32(i, seed, 20) % 24
        gy = 4 + h32(i, seed, 21) % 20
        if im.getpixel((gx, gy))[3] > 0:
            px(im, gx, gy, LEAF[2])
    ellipse(im, 11, 9, 6, 4, LEAF[2])
    outline(im)
    return im


def prop_pine(seed):
    im = img(32, 48)
    rect(im, 14, 36, 18, 46, WOOD[1])
    for i, (cy, hw) in enumerate([(34, 10), (27, 8), (20, 6), (13, 4)]):
        for y in range(cy - 6, cy + 1):
            t = (cy - y) / 6.0
            w = int(2 + hw * t)
            rect(im, 15 - w, y, 15 + w, y, LEAF[1] if i % 2 else LEAF[0])
        px(im, 15, cy - 6, LEAF[4])
    outline(im)
    return im


def prop_bush():
    im = img(20, 16)
    ellipse(im, 6, 10, 5, 4, LEAF[0])
    ellipse(im, 13, 10, 5, 4, LEAF[1])
    ellipse(im, 10, 7, 6, 4, LEAF[2])
    for i in range(6):
        px(im, 4 + i * 2, 8 - (i % 2), FLOWER[i % len(FLOWER)])
    outline(im)
    return im


def prop_rock():
    im = img(20, 15)
    ellipse(im, 7, 10, 6, 4, STONE[0])
    ellipse(im, 13, 10, 5, 4, STONE[1])
    ellipse(im, 10, 7, 6, 4, STONE[2])
    rect(im, 4, 12, 16, 13, STONE[3])
    outline(im)
    return im


def prop_crystal():
    im = img(16, 26)
    rect(im, 6, 8, 9, 22, JADE[0])
    rect(im, 6, 8, 6, 22, JADE[2])
    rect(im, 9, 8, 9, 22, JADE[1])
    rect(im, 5, 12, 10, 20, JADE[0])
    px(im, 7, 6, JADE[1]); px(im, 8, 5, JADE[3]); px(im, 7, 4, JADE[1])
    rect(im, 4, 22, 11, 24, STONE[1])
    outline(im)
    return im


def prop_lantern():
    im = img(12, 26)
    rect(im, 5, 2, 6, 6, WOOD[1])
    rect(im, 3, 7, 8, 17, (60, 50, 44, 255))
    rect(im, 4, 8, 7, 16, (240, 200, 110, 255))
    rect(im, 5, 9, 6, 15, (255, 236, 170, 255))
    rect(im, 3, 17, 8, 19, (60, 50, 44, 255))
    outline(im)
    return im


def prop_sign():
    im = img(16, 22)
    rect(im, 7, 10, 8, 21, WOOD[1])
    rect(im, 2, 3, 13, 11, WOOD[0])
    rect(im, 3, 4, 12, 10, (156, 118, 74, 255))
    rect(im, 4, 6, 11, 6, WOOD[3])
    rect(im, 4, 8, 9, 8, WOOD[3])
    outline(im)
    return im


def prop_shrine():
    im = img(40, 44)
    rect(im, 4, 40, 35, 43, STONE[1])
    rect(im, 8, 20, 31, 40, (176, 168, 152, 255))
    rect(im, 8, 20, 9, 40, (150, 142, 126, 255))
    rect(im, 30, 20, 31, 40, (150, 142, 126, 255))
    for i in range(10):
        rect(im, 2 + i, 20 - i, 37 - i, 20 - i, (58, 72, 84, 255))
    rect(im, 16, 4, 23, 20, (58, 72, 84, 255))
    rect(im, 15, 18, 24, 20, (86, 104, 118, 255))
    rect(im, 16, 30, 23, 40, (74, 52, 36, 255))
    rect(im, 17, 31, 20, 40, (96, 70, 48, 255))
    px(im, 19, 10, JADE[1]); px(im, 20, 10, JADE[0]); px(im, 19, 11, JADE[0])
    outline(im)
    return im


def prop_house():
    im = img(64, 64)
    rect(im, 6, 30, 57, 61, (196, 176, 142, 255))
    rect(im, 6, 30, 7, 61, (168, 148, 116, 255))
    rect(im, 56, 30, 57, 61, (168, 148, 116, 255))
    for i in range(20):
        rect(im, 1 + i, 30 - i, 62 - i, 30 - i, (54, 66, 80, 255) if i % 3 else (64, 78, 92, 255))
    rect(im, 1, 30, 62, 32, (44, 54, 66, 255))
    rect(im, 28, 8, 35, 31, (44, 54, 66, 255))
    rect(im, 30, 44, 39, 61, (78, 54, 36, 255))
    rect(im, 31, 45, 36, 61, (98, 70, 46, 255))
    px(im, 37, 53, GOLD)
    for wx in (14, 46):
        rect(im, wx, 38, wx + 7, 46, (120, 150, 168, 255))
        rect(im, wx, 38, wx + 7, 39, (78, 54, 36, 255))
        rect(im, wx, 38, wx, 46, (78, 54, 36, 255))
        rect(im, wx + 7, 38, wx + 7, 46, (78, 54, 36, 255))
        rect(im, wx, 46, wx + 7, 46, (78, 54, 36, 255))
        px(im, wx + 3, 42, (200, 226, 236, 255))
    outline(im)
    return im


def prop_well():
    im = img(26, 22)
    ellipse(im, 13, 16, 11, 5, STONE[0])
    ellipse(im, 13, 11, 9, 6, STONE[1])
    ellipse(im, 13, 10, 7, 4, (24, 30, 40, 255))
    rect(im, 3, 3, 4, 14, WOOD[1])
    rect(im, 21, 3, 22, 14, WOOD[1])
    rect(im, 3, 3, 22, 4, WOOD[0])
    outline(im)
    return im


def prop_dummy():
    im = img(16, 26)
    rect(im, 7, 20, 8, 25, WOOD[1])
    rect(im, 3, 8, 12, 12, (176, 158, 108, 255))
    rect(im, 5, 4, 10, 20, (156, 130, 82, 255))
    rect(im, 4, 12, 11, 14, (140, 110, 70, 255))
    for i in range(6):
        px(im, 4 + i, 18, (198, 176, 108, 255))
    px(im, 6, 6, INK); px(im, 9, 6, INK)
    outline(im)
    return im


def prop_herb():
    im = img(14, 14)
    rect(im, 6, 8, 7, 12, (74, 110, 58, 255))
    leaf = (96, 168, 92, 255)
    for dx, dy in [(-3, 0), (3, 0), (-2, -3), (2, -3), (0, -4)]:
        ellipse(im, 7 + dx, 8 + dy, 2, 2, leaf)
    for dx, dy in [(-2, -1), (2, -1), (0, -4)]:
        px(im, 7 + dx, 8 + dy, (150, 210, 130, 255))
    px(im, 7, 4, FLOWER[0]); px(im, 6, 4, FLOWER[0])
    px(im, 7, 6, (230, 226, 120, 255))
    outline(im)
    return im


def prop_statue():
    im = img(24, 42)
    rect(im, 4, 38, 19, 41, STONE[1])
    rect(im, 6, 34, 17, 38, STONE[0])
    rect(im, 8, 18, 15, 34, (176, 172, 164, 255))
    ellipse(im, 11, 12, 5, 6, (176, 172, 164, 255))
    rect(im, 9, 8, 14, 12, (176, 172, 164, 255))
    px(im, 10, 11, (120, 118, 112, 255)); px(im, 13, 11, (120, 118, 112, 255))
    outline(im)
    return im


def prop_gate():
    im = img(48, 42)
    for x in (6, 38):
        rect(im, x, 10, x + 3, 41, (120, 78, 54, 255))
        rect(im, x, 10, x, 41, (150, 104, 72, 255))
    rect(im, 2, 6, 45, 10, (94, 60, 42, 255))
    rect(im, 4, 2, 43, 6, (120, 78, 54, 255))
    rect(im, 0, 8, 47, 10, (72, 46, 34, 255))
    rect(im, 18, 12, 29, 16, JADE[0])
    rect(im, 20, 13, 27, 15, JADE[1])
    outline(im)
    return im


def gen_props():
    os.makedirs(os.path.join(OUT, "props"), exist_ok=True)
    props = {
        "tree": prop_tree(1), "tree2": prop_tree(2),
        "pine": prop_pine(3), "bush": prop_bush(), "rock": prop_rock(),
        "jade_crystal": prop_crystal(), "lantern": prop_lantern(),
        "sign": prop_sign(), "shrine": prop_shrine(), "house": prop_house(),
        "well": prop_well(), "dummy": prop_dummy(), "herb": prop_herb(),
        "statue": prop_statue(), "gate": prop_gate(),
    }
    for name, im in props.items():
        im.save(os.path.join(OUT, "props", name + ".png"))


def creature_row(base, belly, frames=4, size=(24, 20)):
    w, h = size
    im = img(w * frames, h)
    for f in range(frames):
        ox = f * w
        leg = 1 if f % 2 else 0
        ellipse(im, ox + 6, 17, 6, 2, (0, 0, 0, 60))
        ellipse(im, ox + 12, 10, 9, 6, base)
        ellipse(im, ox + 12, 12, 7, 4, belly)
        ellipse(im, ox + 20, 8, 5, 4, base)
        px(im, ox + 22, 7, (255, 214, 90, 255))
        px(im, ox + 22, 7, (255, 214, 90, 255))
        px(im, ox + 23, 7, INK)
        px(im, ox + 18, 4, base); px(im, ox + 21, 4, base)
        rect(im, ox + 5, 14 + leg, ox + 6, 18, base)
        rect(im, ox + 9, 15 - leg, ox + 10, 18, base)
        rect(im, ox + 15, 14 + leg, ox + 16, 18, base)
        rect(im, ox + 18, 15 - leg, ox + 19, 18, base)
        rect(im, ox + 3, 7 - leg, ox + 5, 8, base)
        outline(im)
    return im


def gen_creatures():
    os.makedirs(os.path.join(OUT, "creatures"), exist_ok=True)
    creature_row((126, 92, 66, 255), (196, 166, 122, 255)).save(
        os.path.join(OUT, "creatures", "beast.png"))
    creature_row((70, 90, 120, 255), (150, 190, 210, 255), 4, (24, 20)).save(
        os.path.join(OUT, "creatures", "spirit.png"))


def effect_dot(rgb, size, soft=True):
    im = img(size, size)
    c = size // 2
    for y in range(size):
        for x in range(size):
            dx, dy = x - c + 0.5, y - c + 0.5
            d = (dx * dx + dy * dy) ** 0.5
            if d <= size / 2.0:
                a = 255 if not soft else int(255 * (1 - d / (size / 2.0)) ** 0.7)
                px(im, x, y, (rgb[0], rgb[1], rgb[2], max(0, a)))
    return im


def effect_star(rgb, size=9):
    im = img(size, size)
    c = size // 2
    for i in range(size):
        px(im, i, c, rgb)
        px(im, c, i, rgb)
        px(im, c + (i - c), c + (i - c) // 2, rgb)
    px(im, c, c, (255, 255, 255, 255))
    return im


def effect_ring(rgb, size=40):
    im = img(size, size)
    c = size // 2
    for y in range(size):
        for x in range(size):
            d = ((x - c) ** 2 + (y - c) ** 2) ** 0.5
            if abs(d - c + 1) < 1.6:
                a = int(230 * (1 - d / c) + 25)
                px(im, x, y, (rgb[0], rgb[1], rgb[2], min(255, a)))
    return im


def effect_slash(size=28):
    im = img(size, size)
    for t in range(24):
        ang = -0.9 + t / 24.0 * 2.2
        import math
        r = size / 2 - 2
        x = int(size / 2 + math.cos(ang) * r)
        y = int(size / 2 + math.sin(ang) * r)
        px(im, x, y, (255, 255, 255, 230))
        px(im, x, y - 1, (255, 236, 180, 180))
        px(im, x, y + 1, (180, 240, 255, 160))
    return im


def gen_effects():
    os.makedirs(os.path.join(OUT, "effects"), exist_ok=True)
    effect_dot((120, 230, 210), 7).save(os.path.join(OUT, "effects", "mote.png"))
    effect_dot((255, 214, 120), 7).save(os.path.join(OUT, "effects", "spark.png"))
    effect_dot((150, 230, 120), 7).save(os.path.join(OUT, "effects", "leaf.png"))
    effect_dot((200, 170, 255), 9).save(os.path.join(OUT, "effects", "qi.png"))
    effect_star((255, 220, 130)).save(os.path.join(OUT, "effects", "star.png"))
    effect_ring((120, 240, 200)).save(os.path.join(OUT, "effects", "ring.png"))
    effect_ring((255, 210, 130), 40).save(os.path.join(OUT, "effects", "ring_gold.png"))
    effect_slash().save(os.path.join(OUT, "effects", "slash.png"))
    effect_dot((180, 180, 190), 11).save(os.path.join(OUT, "effects", "smoke.png"))


def ui_panel():
    im = img(48, 48)
    rect(im, 0, 0, 47, 47, PARCH[1])
    rect(im, 1, 1, 46, 46, PARCH[0])
    rect(im, 2, 2, 45, 45, (238, 228, 202, 255))
    for x in range(48):
        px(im, x, 0, INK); px(im, x, 47, INK)
    for y in range(48):
        px(im, 0, y, INK); px(im, 47, y, INK)
    for (cx, cy) in [(4, 4), (43, 4), (4, 43), (43, 43)]:
        px(im, cx, cy, GOLD)
        px(im, cx + (1 if cx < 24 else -1), cy, GOLD)
    return im


def ui_slot():
    im = img(20, 20)
    rect(im, 0, 0, 19, 19, INK)
    rect(im, 1, 1, 18, 18, PARCH[2])
    rect(im, 2, 2, 17, 17, (222, 208, 176, 255))
    return im


def ui_icon_herb():
    im = img(16, 16)
    rect(im, 7, 8, 8, 14, (74, 110, 58, 255))
    for dx, dy in [(-3, 0), (3, 0), (-2, -3), (2, -3), (0, -4)]:
        ellipse(im, 8 + dx, 8 + dy, 2, 2, (96, 168, 92, 255))
    px(im, 8, 3, FLOWER[0]); px(im, 7, 3, FLOWER[0])
    outline(im)
    return im


def ui_icon_shard():
    im = img(16, 16)
    rect(im, 6, 3, 9, 12, JADE[0])
    rect(im, 6, 3, 6, 12, JADE[2])
    rect(im, 9, 3, 9, 12, JADE[1])
    px(im, 7, 2, JADE[3]); px(im, 8, 1, JADE[3])
    outline(im)
    return im


def ui_icon_core():
    im = img(16, 16)
    ellipse(im, 8, 8, 5, 5, (170, 90, 200, 255))
    ellipse(im, 8, 8, 3, 3, (220, 150, 240, 255))
    ellipse(im, 8, 8, 1, 1, (255, 240, 255, 255))
    outline(im)
    return im


def ui_icon_coin():
    im = img(16, 16)
    ellipse(im, 8, 8, 6, 6, (180, 140, 60, 255))
    ellipse(im, 8, 8, 5, 5, GOLD)
    rect(im, 7, 6, 8, 10, (150, 110, 40, 255))
    outline(im)
    return im


def gen_ui():
    os.makedirs(os.path.join(OUT, "ui"), exist_ok=True)
    ui_panel().save(os.path.join(OUT, "ui", "panel.png"))
    ui_slot().save(os.path.join(OUT, "ui", "slot.png"))
    icons = img(16 * 4, 16)
    for i, fn in enumerate([ui_icon_herb, ui_icon_shard, ui_icon_core, ui_icon_coin]):
        icons.alpha_composite(fn(), (i * 16, 0))
    icons.save(os.path.join(OUT, "ui", "icons.png"))


def main():
    os.makedirs(OUT, exist_ok=True)
    gen_terrain()
    gen_characters()
    gen_props()
    gen_creatures()
    gen_effects()
    gen_ui()
    print("generated assets in", OUT)


if __name__ == "__main__":
    main()
