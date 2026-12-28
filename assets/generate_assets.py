#!/usr/bin/env python3
"""
Procedural 16x16 Pixel-Art & 9-Slice UI Asset Generator for Cozy Farm Android.
All generated assets are 100% original (CC0) and use a unified warm Stardew/Harvest Moon palette.
"""
import math
import os
import struct
import zlib

OUT_DIR = os.path.dirname(os.path.abspath(__file__))


def save_png(path: str, width: int, height: int, pixels: bytearray) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    raw = bytearray()
    stride = width * 4
    for y in range(height):
        raw.append(0)  # filter type 0
        raw.extend(pixels[y * stride:(y + 1) * stride])

    def chunk(tag: bytes, data: bytes) -> bytes:
        return struct.pack("!I", len(data)) + tag + data + struct.pack("!I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    ihdr = struct.pack("!IIBBBBB", width, height, 8, 6, 0, 0, 0)
    idat = zlib.compress(bytes(raw), 9)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)


class Canvas:
    def __init__(self, w: int, h: int):
        self.w = w
        self.h = h
        self.buf = bytearray(w * h * 4)

    def px(self, x: int, y: int, col: tuple) -> None:
        if 0 <= x < self.w and 0 <= y < self.h:
            r, g, b, a = col
            idx = (y * self.w + x) * 4
            if a == 255:
                self.buf[idx:idx + 4] = bytes((r, g, b, a))
            elif a > 0:
                da = self.buf[idx + 3]
                if da == 0:
                    self.buf[idx:idx + 4] = bytes((r, g, b, a))
                else:
                    fa = a / 255.0
                    inv = 1.0 - fa
                    self.buf[idx] = int(r * fa + self.buf[idx] * inv)
                    self.buf[idx + 1] = int(g * fa + self.buf[idx + 1] * inv)
                    self.buf[idx + 2] = int(b * fa + self.buf[idx + 2] * inv)
                    self.buf[idx + 3] = min(255, int(a + da * inv))

    def rect(self, x: int, y: int, w: int, h: int, col: tuple) -> None:
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                self.px(xx, yy, col)

    def clear_rect(self, x: int, y: int, w: int, h: int) -> None:
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                if 0 <= xx < self.w and 0 <= yy < self.h:
                    idx = (yy * self.w + xx) * 4
                    self.buf[idx:idx + 4] = b"\x00\x00\x00\x00"

    def hline(self, x: int, y: int, w: int, col: tuple) -> None:
        for xx in range(x, x + w):
            self.px(xx, y, col)

    def vline(self, x: int, y: int, h: int, col: tuple) -> None:
        for yy in range(y, y + h):
            self.px(x, yy, col)

    def ellipse(self, cx: float, cy: float, rx: float, ry: float, col: tuple) -> None:
        for y in range(int(cy - ry - 1), int(cy + ry + 2)):
            for x in range(int(cx - rx - 1), int(cx + rx + 2)):
                dx = (x + 0.5 - cx) / rx
                dy = (y + 0.5 - cy) / ry
                if dx * dx + dy * dy <= 1.0:
                    self.px(x, y, col)

    def save(self, rel_path: str) -> None:
        save_png(os.path.join(OUT_DIR, rel_path), self.w, self.h, self.buf)


# Unified Warm Cozy Palette
OUTLINE = (42, 29, 23, 255)
GRASS_BASE = (99, 171, 63, 255)
GRASS_LIGHT = (126, 196, 82, 255)
GRASS_DARK = (79, 145, 50, 255)
GRASS_DEEP = (62, 117, 41, 255)

DIRT_LIGHT = (212, 165, 108, 255)
DIRT_MID = (189, 137, 81, 255)
DIRT_DARK = (153, 103, 56, 255)

SOIL_DRY = (148, 96, 54, 255)
SOIL_DRY_DARK = (115, 70, 37, 255)
SOIL_DRY_LIGHT = (176, 120, 72, 255)

SOIL_WET = (84, 48, 28, 255)
SOIL_WET_DARK = (61, 33, 18, 255)
SOIL_WET_GLINT = (115, 72, 46, 255)

WATER_BASE = (67, 136, 199, 255)
WATER_LIGHT = (103, 175, 224, 255)
WATER_FOAM = (182, 226, 247, 255)
WATER_DEEP = (49, 107, 166, 255)

WOOD_DARK = (74, 40, 16, 255)
WOOD_MID = (140, 82, 40, 255)
WOOD_LIGHT = (189, 122, 64, 255)
WOOD_HIGH = (219, 158, 94, 255)
PARCHMENT = (245, 230, 200, 255)
PARCHMENT_SHADE = (227, 206, 168, 255)


def hash2(x: int, y: int, seed: int = 0) -> int:
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = (n ^ (n >> 13)) * 1274126177 & 0xFFFFFFFF
    return (n ^ (n >> 16)) & 0xFF


def gen_terrain() -> None:
    # 8 cols x 6 rows of 16x16 = 128x96
    c = Canvas(128, 96)

    # Row 0: 4 Grass variants + 4 Wildflower/clover/pebble grass tiles
    for col in range(8):
        ox = col * 16
        for y in range(16):
            for x in range(16):
                h = hash2(x, y, col + 11)
                if h < 28:
                    c.px(ox + x, y, GRASS_DARK)
                elif h > 228:
                    c.px(ox + x, y, GRASS_LIGHT)
                else:
                    c.px(ox + x, y, GRASS_BASE)
        # Blade tufts
        for bx, by in [(3, 4), (11, 11), (7, 13)]:
            if (col + bx) % 2 == 0:
                c.px(ox + bx, by, GRASS_DARK)
                c.px(ox + bx, by - 1, GRASS_LIGHT)
                c.px(ox + bx + 1, by - 1, GRASS_LIGHT)
        if col == 4:  # White & yellow daisies
            for fx, fy, fc in [(4, 5, (255, 248, 220, 255)), (11, 10, (255, 214, 70, 255))]:
                c.px(ox + fx, fy, (240, 150, 40, 255))
                c.px(ox + fx - 1, fy, fc)
                c.px(ox + fx + 1, fy, fc)
                c.px(ox + fx, fy - 1, fc)
                c.px(ox + fx, fy + 1, fc)
        elif col == 5:  # Pink/lavender wildflowers
            for fx, fy in [(5, 9), (12, 4)]:
                c.px(ox + fx, fy, (255, 230, 140, 255))
                c.px(ox + fx - 1, fy, (242, 148, 178, 255))
                c.px(ox + fx + 1, fy, (242, 148, 178, 255))
                c.px(ox + fx, fy - 1, (242, 148, 178, 255))
        elif col == 6:  # Clover patch
            for cx, cy in [(4, 4), (10, 8), (6, 12)]:
                c.px(ox + cx, cy, GRASS_DEEP)
                c.px(ox + cx + 1, cy, GRASS_LIGHT)
                c.px(ox + cx, cy + 1, GRASS_LIGHT)
        elif col == 7:  # Small warm pebbles
            c.rect(ox + 4, 10, 3, 2, (168, 158, 145, 255))
            c.px(ox + 5, 10, (205, 196, 182, 255))
            c.rect(ox + 10, 5, 2, 2, (148, 138, 126, 255))

    # Row 1: Dirt Path (0=center, 1=N edge, 2=S edge, 3=W edge, 4=E edge, 5=all-round, 6=stone path, 7=grass-tuft)
    for col in range(8):
        ox, oy = col * 16, 16
        for y in range(16):
            for x in range(16):
                h = hash2(x, y, col + 31)
                if col == 6:  # Cobble stepping stone
                    c.px(ox + x, oy + y, GRASS_BASE)
                else:
                    edge = False
                    if col == 1 and y < 3:
                        edge = (y == 0) or (y == 1 and h < 150) or (y == 2 and h < 60)
                    elif col == 2 and y > 12:
                        edge = (y == 15) or (y == 14 and h < 150) or (y == 13 and h < 60)
                    elif col == 3 and x < 3:
                        edge = (x == 0) or (x == 1 and h < 150) or (x == 2 and h < 60)
                    elif col == 4 and x > 12:
                        edge = (x == 15) or (x == 14 and h < 150) or (x == 13 and h < 60)
                    elif col == 5:
                        d = math.hypot(x - 7.5, y - 7.5)
                        edge = d > 6.8
                    if edge:
                        c.px(ox + x, oy + y, GRASS_DARK if h < 90 else GRASS_BASE)
                    else:
                        c.px(ox + x, oy + y, DIRT_DARK if h < 35 else (DIRT_LIGHT if h > 215 else DIRT_MID))
        if col == 6:
            # Draw 3 rounded stepping stones
            c.ellipse(5, oy + 5, 3.2, 2.4, (158, 152, 144, 255))
            c.ellipse(4.5, oy + 4.5, 2.2, 1.5, (196, 190, 180, 255))
            c.ellipse(11, oy + 11, 3.0, 2.2, (150, 144, 136, 255))
            c.ellipse(10.5, oy + 10.5, 2.0, 1.4, (188, 182, 174, 255))

    # Row 2: Water frames (0,1,2) & Shoreline edges (3=top, 4=bottom, 5=left, 6=right, 7=pond center)
    for col in range(8):
        ox, oy = col * 16, 32
        for y in range(16):
            for x in range(16):
                h = hash2(x, y, col + 53)
                wcol = WATER_DEEP if h < 30 else WATER_BASE
                c.px(ox + x, oy + y, wcol)
        # Shimmer lines
        shift = (col % 3) * 3
        c.hline(ox + (2 + shift) % 12, oy + 4, 4, WATER_LIGHT)
        c.hline(ox + (7 + shift) % 11, oy + 11, 3, WATER_FOAM)
        if col == 3:
            c.rect(ox, oy, 16, 3, GRASS_DARK)
            c.hline(ox, oy + 3, 16, DIRT_MID)
        elif col == 4:
            c.rect(ox, oy + 13, 16, 3, GRASS_DARK)
            c.hline(ox, oy + 12, 16, DIRT_MID)
        elif col == 5:
            c.rect(ox, oy, 3, 16, GRASS_DARK)
            c.vline(ox + 3, oy, 16, DIRT_MID)
        elif col == 6:
            c.rect(ox + 13, oy, 3, 16, GRASS_DARK)
            c.vline(ox + 12, oy, 16, DIRT_MID)

    # Row 3: Tilled Soil Dry (0..3) & Watered Soil Wet (4..7)
    for col in range(8):
        ox, oy = col * 16, 48
        wet = col >= 4
        base = SOIL_WET if wet else SOIL_DRY
        dark = SOIL_WET_DARK if wet else SOIL_DRY_DARK
        light = SOIL_WET_GLINT if wet else SOIL_DRY_LIGHT
        # Rounded soil patch
        for y in range(1, 15):
            for x in range(1, 15):
                if (x in (1, 14)) and (y in (1, 14)):
                    continue
                h = hash2(x, y, col + 71)
                if y % 3 == 0:
                    c.px(ox + x, oy + y, dark)
                elif h > 210:
                    c.px(ox + x, oy + y, light)
                else:
                    c.px(ox + x, oy + y, base)
        # Top/left rim highlight
        c.hline(ox + 2, oy + 1, 12, light)
        # Bottom shadow
        c.hline(ox + 2, oy + 14, 12, dark)

    # Row 4: Wooden Fences (0=post, 1=horiz, 2=vert, 3=corner) & Dock Planks (4..5)
    # Post
    c.rect(6, 66, 4, 12, WOOD_DARK)
    c.rect(7, 67, 2, 10, WOOD_MID)
    c.hline(7, 67, 2, WOOD_HIGH)
    # Horiz fence
    ox = 16
    c.rect(ox, 68, 16, 3, WOOD_DARK)
    c.hline(ox, 69, 16, WOOD_MID)
    c.rect(ox + 6, 66, 4, 12, WOOD_DARK)
    c.rect(ox + 7, 67, 2, 10, WOOD_LIGHT)
    # Vert fence
    ox = 32
    c.rect(ox + 6, 64, 4, 16, WOOD_DARK)
    c.rect(ox + 7, 64, 2, 16, WOOD_MID)
    # Dock planks
    ox = 64
    for y in range(16):
        c.hline(ox, 64 + y, 16, WOOD_DARK if y % 4 == 0 else (WOOD_HIGH if y % 4 == 1 else WOOD_LIGHT))

    c.save("sprites/terrain_tileset.png")


def gen_crops_and_props() -> None:
    # 8 cols x 8 rows of 16x16 = 128x128
    # Rows 0..5: 6 crops (parsnip, strawberry, melon, pumpkin, moonberry, glowshroom)
    # Cols: 0=seed, 1=sprout, 2=mid, 3=mature, 4=withered
    # Row 6: 0=sprinkler, 1=scarecrow, 2=weed, 3=rock, 4=log
    c = Canvas(128, 128)

    crop_colors = [
        ((245, 232, 185, 255), (214, 193, 135, 255), (85, 178, 62, 255)),   # parsnip
        ((224, 52, 68, 255), (168, 30, 45, 255), (68, 162, 56, 255)),      # strawberry
        ((96, 186, 84, 255), (56, 125, 52, 255), (145, 212, 96, 255)),     # melon
        ((238, 132, 38, 255), (186, 88, 22, 255), (72, 156, 54, 255)),     # pumpkin
        ((152, 92, 224, 255), (104, 54, 174, 255), (88, 174, 128, 255)),   # moonberry
        ((82, 224, 235, 255), (44, 158, 178, 255), (242, 232, 145, 255)),  # glowshroom
    ]

    for row, (main_c, shade_c, leaf_c) in enumerate(crop_colors):
        oy = row * 16
        # Col 0: Seeds
        for sx, sy in [(5, 11), (9, 10), (7, 12), (10, 12)]:
            c.px(sx, oy + sy, (218, 188, 128, 255))
            c.px(sx, oy + sy + 1, OUTLINE)

        # Col 1: Sprout
        ox = 16
        c.vline(ox + 7, oy + 9, 5, (64, 138, 44, 255))
        c.rect(ox + 5, oy + 8, 2, 2, leaf_c)
        c.rect(ox + 8, oy + 7, 2, 2, leaf_c)

        # Col 2: Mid growth
        ox = 32
        c.ellipse(ox + 8, oy + 9, 4.5, 3.5, (52, 125, 42, 255))
        c.ellipse(ox + 7.5, oy + 8, 3.5, 2.5, leaf_c)
        c.px(ox + 6, oy + 7, main_c)
        c.px(ox + 9, oy + 8, main_c)

        # Col 3: Mature ready!
        ox = 48
        if row == 0:  # Parsnip
            c.ellipse(ox + 8, oy + 5, 4, 2.5, leaf_c)
            c.rect(ox + 6, oy + 7, 4, 5, main_c)
            c.rect(ox + 7, oy + 12, 2, 2, shade_c)
            c.px(ox + 7, oy + 8, (255, 250, 230, 255))
        elif row == 1:  # Strawberry bush
            c.ellipse(ox + 8, oy + 9, 5, 4.5, (48, 120, 42, 255))
            c.ellipse(ox + 8, oy + 8, 4, 3.5, leaf_c)
            for bx, by in [(5, 8), (10, 9), (7, 11)]:
                c.rect(ox + bx, oy + by, 2, 2, main_c)
                c.px(ox + bx, oy + by, (255, 160, 170, 255))
        elif row == 2:  # Melon
            c.ellipse(ox + 8, oy + 10, 5, 4.2, main_c)
            c.vline(ox + 6, oy + 7, 6, shade_c)
            c.vline(ox + 10, oy + 7, 6, shade_c)
            c.px(ox + 7, oy + 8, (185, 240, 140, 255))
            c.rect(ox + 7, oy + 4, 2, 2, leaf_c)
        elif row == 3:  # Pumpkin
            c.ellipse(ox + 8, oy + 10, 5.5, 4, main_c)
            c.vline(ox + 6, oy + 7, 6, shade_c)
            c.vline(ox + 10, oy + 7, 6, shade_c)
            c.rect(ox + 7, oy + 4, 2, 2, leaf_c)
            c.px(ox + 7, oy + 8, (255, 185, 95, 255))
        elif row == 4:  # Moonberry
            c.ellipse(ox + 8, oy + 9, 4.5, 4, (54, 118, 92, 255))
            for bx, by in [(5, 7), (10, 8), (7, 10)]:
                c.rect(ox + bx, oy + by, 3, 3, main_c)
                c.px(ox + bx, oy + by, (220, 195, 255, 255))
        elif row == 5:  # Glowshroom
            c.rect(ox + 6, oy + 9, 4, 5, (235, 225, 200, 255))
            c.ellipse(ox + 8, oy + 7, 5.5, 3.5, main_c)
            c.px(ox + 6, oy + 6, (220, 255, 255, 255))
            c.px(ox + 10, oy + 7, (220, 255, 255, 255))

        # Col 4: Withered
        ox = 64
        c.vline(ox + 8, oy + 8, 6, (108, 82, 56, 255))
        c.rect(ox + 5, oy + 9, 2, 2, (132, 102, 72, 255))
        c.rect(ox + 9, oy + 10, 2, 2, (132, 102, 72, 255))

    # Row 6: Props
    # 0=sprinkler, 1=scarecrow, 2=weed, 3=rock, 4=log
    oy = 96
    # 0: Sprinkler
    c.rect(6, oy + 8, 4, 6, (95, 108, 122, 255))
    c.rect(4, oy + 6, 8, 3, (165, 182, 198, 255))
    c.px(7, oy + 5, (110, 215, 245, 255))
    # 1: Scarecrow
    ox = 16
    c.vline(ox + 8, oy + 7, 8, WOOD_DARK)
    c.hline(ox + 3, oy + 8, 10, WOOD_MID)
    c.rect(ox + 6, oy + 7, 4, 5, (214, 98, 52, 255))
    c.rect(ox + 6, oy + 4, 4, 3, (238, 204, 138, 255))
    c.rect(ox + 4, oy + 3, 8, 2, (218, 178, 78, 255))
    c.rect(ox + 6, oy + 1, 4, 2, (198, 154, 62, 255))
    # 2: Weed
    ox = 32
    for wx, wh in [(5, 5), (8, 7), (11, 4)]:
        c.vline(ox + wx, oy + 13 - wh, wh, GRASS_DEEP)
        c.px(ox + wx, oy + 13 - wh, GRASS_LIGHT)
    # 3: Rock
    ox = 48
    c.ellipse(ox + 8, oy + 10, 5, 4, (118, 122, 128, 255))
    c.ellipse(ox + 7, oy + 9, 3.5, 2.5, (162, 168, 175, 255))
    # 4: Log
    ox = 64
    c.rect(ox + 3, oy + 8, 10, 5, WOOD_DARK)
    c.rect(ox + 4, oy + 9, 8, 3, WOOD_MID)
    c.rect(ox + 11, oy + 9, 2, 3, DIRT_LIGHT)
    # 5: artisan_preserves_jar (wooden jam barrel)
    ox = 80
    c.rect(ox + 3, oy + 3, 10, 12, OUTLINE)
    c.rect(ox + 4, oy + 4, 8, 10, WOOD_MID)
    c.vline(ox + 5, oy + 5, 8, WOOD_LIGHT)
    c.vline(ox + 10, oy + 5, 8, WOOD_DARK)
    c.hline(ox + 4, oy + 6, 8, (76, 84, 96, 255))
    c.hline(ox + 4, oy + 11, 8, (76, 84, 96, 255))
    c.rect(ox + 4, oy + 2, 8, 3, OUTLINE)
    c.rect(ox + 5, oy + 3, 6, 1, (198, 48, 72, 255))
    c.px(ox + 7, oy + 3, (248, 148, 168, 255))
    # 6: artisan_cheese_press (wooden press frame with cheese wheel)
    ox = 96
    c.rect(ox + 3, oy + 11, 10, 4, OUTLINE)
    c.rect(ox + 4, oy + 12, 8, 2, WOOD_DARK)
    c.vline(ox + 3, oy + 4, 8, OUTLINE)
    c.vline(ox + 12, oy + 4, 8, OUTLINE)
    c.vline(ox + 4, oy + 4, 8, WOOD_MID)
    c.vline(ox + 11, oy + 4, 8, WOOD_MID)
    c.rect(ox + 3, oy + 3, 10, 2, OUTLINE)
    c.hline(ox + 4, oy + 4, 8, WOOD_LIGHT)
    c.rect(ox + 7, oy + 1, 2, 3, (146, 158, 178, 255))
    c.hline(ox + 6, oy + 1, 4, OUTLINE)
    c.rect(ox + 5, oy + 7, 6, 4, (246, 202, 68, 255))
    c.hline(ox + 5, oy + 7, 6, (255, 238, 148, 255))
    c.hline(ox + 5, oy + 6, 6, WOOD_LIGHT)
    # 7: sprinkler_lv2 (golden/iridium quality sprinkler)
    ox = 112
    c.rect(ox + 5, oy + 8, 6, 6, OUTLINE)
    c.rect(ox + 6, oy + 9, 4, 4, (214, 158, 36, 255))
    c.vline(ox + 7, oy + 9, 4, (248, 214, 88, 255))
    c.rect(ox + 2, oy + 5, 12, 4, OUTLINE)
    c.rect(ox + 3, oy + 6, 10, 2, (248, 214, 88, 255))
    c.rect(ox + 6, oy + 3, 4, 4, OUTLINE)
    c.rect(ox + 7, oy + 4, 2, 2, (98, 224, 248, 255))
    c.px(ox + 3, oy + 6, (184, 244, 255, 255))
    c.px(ox + 12, oy + 6, (184, 244, 255, 255))

    # Row 7: Wild Forageables + Artisan Outputs + Ancient Tree Trophy
    oy = 112
    # 0: Wild Berry Bush (forage_berry)
    ox = 0
    c.ellipse(ox + 8, oy + 10, 5, 4, GRASS_DEEP)
    c.ellipse(ox + 8, oy + 9, 4, 3, GRASS_BASE)
    c.px(ox + 6, oy + 8, GRASS_LIGHT)
    c.px(ox + 10, oy + 8, GRASS_LIGHT)
    for bx, by in [(5, 9), (8, 8), (10, 10), (7, 11)]:
        c.rect(ox + bx, oy + by, 2, 2, (216, 48, 72, 255))
        c.px(ox + bx, oy + by, (250, 120, 138, 255))
    # 1: Forest Mushroom (forage_mushroom)
    ox = 16
    c.rect(ox + 6, oy + 9, 4, 5, (238, 224, 198, 255))
    c.rect(ox + 7, oy + 10, 2, 4, (214, 194, 162, 255))
    c.ellipse(ox + 8, oy + 7, 5, 3, (196, 68, 52, 255))
    c.hline(ox + 4, oy + 6, 8, (224, 92, 72, 255))
    c.px(ox + 6, oy + 6, (250, 240, 220, 255))
    c.px(ox + 10, oy + 7, (250, 240, 220, 255))
    c.px(ox + 8, oy + 5, (250, 240, 220, 255))
    # 2: Wildflower (forage_wildflower)
    ox = 32
    c.vline(ox + 8, oy + 8, 6, GRASS_BASE)
    c.px(ox + 6, oy + 11, GRASS_LIGHT)
    c.px(ox + 10, oy + 10, GRASS_LIGHT)
    for fx, fy in [(8, 4), (6, 6), (10, 6), (8, 8)]:
        c.rect(ox + fx - 1, oy + fy, 2, 2, (242, 168, 212, 255))
    c.rect(ox + 7, oy + 5, 2, 2, (250, 224, 88, 255))
    # 3: artisan_berry_jam (Selai Beri Artisan)
    ox = 48
    c.rect(ox + 4, oy + 5, 8, 9, OUTLINE)
    c.rect(ox + 5, oy + 6, 6, 7, (164, 34, 88, 255))
    c.rect(ox + 6, oy + 7, 2, 3, (226, 82, 136, 255))
    c.rect(ox + 6, oy + 9, 4, 3, PARCHMENT)
    c.rect(ox + 4, oy + 3, 8, 3, OUTLINE)
    c.rect(ox + 5, oy + 4, 6, 1, (242, 218, 164, 255))
    c.px(ox + 7, oy + 3, (214, 48, 72, 255))
    # 4: artisan_pickles (Acar Sayur)
    ox = 64
    c.rect(ox + 4, oy + 5, 8, 9, OUTLINE)
    c.rect(ox + 5, oy + 6, 6, 7, (148, 212, 146, 255))
    c.rect(ox + 6, oy + 7, 2, 5, (64, 152, 58, 255))
    c.rect(ox + 9, oy + 8, 2, 4, (78, 174, 66, 255))
    c.px(ox + 8, oy + 7, (238, 246, 210, 255))
    c.rect(ox + 4, oy + 3, 8, 3, OUTLINE)
    c.rect(ox + 5, oy + 4, 6, 1, WOOD_LIGHT)
    # 5: artisan_aged_cheese (Keju Tua)
    ox = 80
    c.rect(ox + 2, oy + 7, 12, 7, OUTLINE)
    c.rect(ox + 4, oy + 5, 8, 3, OUTLINE)
    c.rect(ox + 3, oy + 8, 10, 5, (218, 148, 38, 255))
    c.rect(ox + 5, oy + 6, 6, 2, (246, 194, 72, 255))
    c.px(ox + 6, oy + 10, (164, 98, 22, 255))
    c.px(ox + 10, oy + 9, (164, 98, 22, 255))
    # 6: artisan_golden_cheese (Keju Emas)
    ox = 96
    c.rect(ox + 2, oy + 7, 12, 7, OUTLINE)
    c.rect(ox + 4, oy + 5, 8, 3, OUTLINE)
    c.rect(ox + 3, oy + 8, 10, 5, (246, 202, 58, 255))
    c.rect(ox + 5, oy + 6, 6, 2, (255, 242, 152, 255))
    c.px(ox + 6, oy + 10, (206, 148, 28, 255))
    c.px(ox + 10, oy + 9, (206, 148, 28, 255))
    c.px(ox + 3, oy + 4, (255, 248, 188, 255))
    c.px(ox + 12, oy + 5, (255, 248, 188, 255))
    # 7: trophy_ancient_tree (Piala Pohon Kuno)
    ox = 112
    c.rect(ox + 4, oy + 12, 8, 3, OUTLINE)
    c.rect(ox + 5, oy + 13, 6, 1, WOOD_MID)
    c.rect(ox + 6, oy + 9, 4, 3, OUTLINE)
    c.rect(ox + 7, oy + 9, 2, 3, (246, 202, 68, 255))
    c.ellipse(ox + 8, oy + 5, 5.2, 4.2, OUTLINE)
    c.ellipse(ox + 8, oy + 5, 4.2, 3.2, GRASS_BASE)
    c.ellipse(ox + 7, oy + 4, 2.5, 1.8, GRASS_LIGHT)
    c.px(ox + 6, oy + 5, (255, 238, 148, 255))
    c.px(ox + 10, oy + 4, (132, 232, 244, 255))

    c.save("sprites/crops_and_props.png")


def draw_character_frame(c: Canvas, ox: int, oy: int, direction: int, frame: int,
                         hair: tuple, shirt: tuple, pants: tuple, hat: tuple = None, tool_pose: bool = False) -> None:
    # 16x24 character frame
    skin = (245, 204, 168, 255)
    skin_shade = (218, 172, 134, 255)
    bob = 1 if (frame in (1, 3)) else 0
    leg_l = -1 if frame == 1 else (1 if frame == 3 else 0)
    leg_r = 1 if frame == 1 else (-1 if frame == 3 else 0)

    # Head
    c.rect(ox + 4, oy + 4 + bob, 8, 7, OUTLINE)
    c.rect(ox + 5, oy + 5 + bob, 6, 5, skin)
    if direction == 0:  # Down
        c.px(ox + 6, oy + 8 + bob, OUTLINE)
        c.px(ox + 9, oy + 8 + bob, OUTLINE)
        c.hline(ox + 5, oy + 5 + bob, 6, hair)
        c.px(ox + 5, oy + 6 + bob, hair)
        c.px(ox + 10, oy + 6 + bob, hair)
    elif direction == 1:  # Up
        c.rect(ox + 5, oy + 5 + bob, 6, 5, hair)
    elif direction == 2:  # Left
        c.px(ox + 6, oy + 8 + bob, OUTLINE)
        c.rect(ox + 7, oy + 5 + bob, 4, 5, hair)
    elif direction == 3:  # Right
        c.px(ox + 9, oy + 8 + bob, OUTLINE)
        c.rect(ox + 5, oy + 5 + bob, 4, 5, hair)

    if hat:
        c.rect(ox + 3, oy + 3 + bob, 10, 2, hat)
        c.rect(ox + 5, oy + 1 + bob, 6, 2, hat)

    # Body / Shirt
    c.rect(ox + 4, oy + 11 + bob, 8, 6, OUTLINE)
    c.rect(ox + 5, oy + 12 + bob, 6, 4, shirt)
    if tool_pose:
        c.rect(ox + 2, oy + 10 + bob, 3, 2, skin_shade)
    else:
        c.rect(ox + 3, oy + 12 + bob + (1 if frame == 1 else 0), 2, 3, shirt)
        c.rect(ox + 11, oy + 12 + bob + (1 if frame == 3 else 0), 2, 3, shirt)

    # Legs / Boots
    c.rect(ox + 5, oy + 17 + leg_l, 2, 4, pants)
    c.rect(ox + 9, oy + 17 + leg_r, 2, 4, pants)
    c.rect(ox + 5, oy + 20 + leg_l, 2, 2, OUTLINE)
    c.rect(ox + 9, oy + 20 + leg_r, 2, 2, OUTLINE)


def gen_characters() -> None:
    # Player: 64x120 (4 cols x 5 rows of 16x24)
    p = Canvas(64, 120)
    for row in range(4):
        for col in range(4):
            draw_character_frame(p, col * 16, row * 24, row, col,
                                 hair=(112, 68, 38, 255),
                                 shirt=(62, 134, 198, 255),
                                 pants=(78, 92, 128, 255),
                                 hat=(224, 184, 88, 255))
    # Row 4: Tool use 4 directions
    for col in range(4):
        draw_character_frame(p, col * 16, 96, col, 1,
                             hair=(112, 68, 38, 255),
                             shirt=(62, 134, 198, 255),
                             pants=(78, 92, 128, 255),
                             hat=(224, 184, 88, 255),
                             tool_pose=True)
    p.save("sprites/player_sheet.png")

    # Aria: 64x96
    a = Canvas(64, 96)
    for row in range(4):
        for col in range(4):
            draw_character_frame(a, col * 16, row * 24, row, col,
                                 hair=(138, 72, 48, 255),
                                 shirt=(226, 118, 148, 255),
                                 pants=(168, 86, 112, 255))
    a.save("sprites/npc_aria_sheet.png")

    # Bima: 64x96
    b = Canvas(64, 96)
    for row in range(4):
        for col in range(4):
            draw_character_frame(b, col * 16, row * 24, row, col,
                                 hair=(48, 42, 46, 255),
                                 shirt=(76, 152, 82, 255),
                                 pants=(98, 74, 52, 255),
                                 hat=(196, 86, 62, 255))
    b.save("sprites/npc_bima_sheet.png")

    # Contact shadow (16x8)
    sh = Canvas(16, 8)
    sh.ellipse(8, 4, 6.0, 2.8, (20, 18, 16, 110))
    sh.save("sprites/shadow_ellipse.png")

    # Speech/Interact bubble (16x16)
    sb = Canvas(16, 16)
    sb.rect(2, 2, 12, 9, OUTLINE)
    sb.rect(3, 3, 10, 7, PARCHMENT)
    sb.rect(6, 11, 3, 2, OUTLINE)
    sb.px(7, 11, PARCHMENT)
    for dx in (5, 8, 11):
        sb.px(dx, 6, (98, 62, 36, 255))
    sb.save("sprites/speech_bubble.png")


def gen_landmarks() -> None:
    # 1. Tree (32x36)
    t = Canvas(32, 36)
    t.ellipse(16, 32, 9, 3, (20, 18, 16, 95))
    t.rect(13, 20, 6, 12, WOOD_DARK)
    t.rect(14, 21, 4, 10, WOOD_MID)
    t.ellipse(16, 14, 12, 10, GRASS_DEEP)
    t.ellipse(15, 13, 10, 8, GRASS_DARK)
    t.ellipse(14, 11, 8, 6, GRASS_BASE)
    t.ellipse(12, 9, 5, 3.5, GRASS_LIGHT)
    t.save("sprites/tree.png")

    # 2. Farmhouse / Bed Shelter (48x48)
    fh = Canvas(48, 48)
    fh.ellipse(24, 43, 20, 4, (20, 18, 16, 95))
    # Walls
    fh.rect(6, 20, 36, 22, OUTLINE)
    fh.rect(7, 21, 34, 20, PARCHMENT_SHADE)
    # Timber beams
    fh.rect(7, 21, 3, 20, WOOD_MID)
    fh.rect(38, 21, 3, 20, WOOD_MID)
    fh.rect(7, 38, 34, 3, WOOD_DARK)
    # Roof (warm terracotta-red shingles)
    for ry in range(16):
        inset = max(0, 14 - ry)
        fh.hline(4 + inset, 6 + ry, 40 - inset * 2, (168, 62, 52, 255) if ry % 3 != 0 else (132, 44, 38, 255))
    fh.hline(18, 6, 12, (212, 96, 78, 255))
    # Door
    fh.rect(19, 28, 10, 13, WOOD_DARK)
    fh.rect(20, 29, 8, 12, WOOD_LIGHT)
    fh.px(26, 35, (245, 212, 88, 255))
    # Warm Glowing Window
    fh.rect(31, 26, 6, 6, WOOD_DARK)
    fh.rect(32, 27, 4, 4, (255, 224, 120, 255))
    fh.save("sprites/landmark_house.png")

    # 3. Shipping Bin (24x24)
    sb = Canvas(24, 24)
    sb.ellipse(12, 20, 9, 3, (20, 18, 16, 95))
    sb.rect(3, 7, 18, 13, OUTLINE)
    sb.rect(4, 8, 16, 4, WOOD_HIGH)
    sb.rect(4, 12, 16, 7, WOOD_MID)
    sb.rect(4, 11, 16, 2, (88, 92, 104, 255))
    sb.rect(10, 10, 4, 3, (224, 192, 82, 255))
    sb.save("sprites/landmark_bin.png")

    # 4. Shop Stall (32x32)
    sh = Canvas(32, 32)
    sh.ellipse(16, 28, 13, 3, (20, 18, 16, 95))
    sh.rect(4, 14, 24, 14, OUTLINE)
    sh.rect(5, 15, 22, 12, WOOD_MID)
    sh.rect(6, 16, 20, 5, WOOD_HIGH)
    # Striped awning
    for x in range(3, 29):
        col = (204, 58, 58, 255) if ((x - 3) // 4) % 2 == 0 else (248, 240, 222, 255)
        sh.vline(x, 6, 8, col)
    sh.hline(3, 14, 26, OUTLINE)
    sh.save("sprites/landmark_shop.png")

    # 5. Pond Dock (32x24)
    pd = Canvas(32, 24)
    pd.ellipse(16, 12, 14, 9, WATER_DEEP)
    pd.ellipse(16, 12, 12, 7, WATER_BASE)
    pd.hline(10, 10, 6, WATER_LIGHT)
    pd.hline(15, 14, 5, WATER_FOAM)
    # Wooden dock planks on right
    pd.rect(18, 7, 12, 10, WOOD_DARK)
    for y in range(8, 16, 2):
        pd.hline(19, y, 10, WOOD_LIGHT)
    pd.save("sprites/landmark_pond.png")

    # 6. Coop (40x36)
    cp = Canvas(40, 36)
    cp.ellipse(20, 32, 16, 3.5, (20, 18, 16, 95))
    cp.rect(6, 14, 28, 18, OUTLINE)
    cp.rect(7, 15, 26, 16, (218, 168, 86, 255))
    for ry in range(10):
        inset = max(0, 10 - ry)
        cp.hline(4 + inset, 5 + ry, 32 - inset * 2, (186, 72, 52, 255))
    cp.rect(16, 22, 8, 9, WOOD_DARK)
    cp.rect(17, 23, 6, 8, (64, 40, 24, 255))
    cp.save("sprites/landmark_coop.png")

    # 7. Mine Entrance (36x32)
    mn = Canvas(36, 32)
    mn.ellipse(18, 28, 15, 3, (20, 18, 16, 95))
    mn.ellipse(18, 18, 14, 11, (108, 112, 122, 255))
    mn.ellipse(17, 16, 12, 9, (138, 142, 152, 255))
    mn.rect(11, 15, 14, 13, (28, 24, 30, 255))
    mn.rect(10, 14, 3, 14, WOOD_MID)
    mn.rect(23, 14, 3, 14, WOOD_MID)
    mn.rect(10, 13, 16, 3, WOOD_DARK)
    mn.px(11, 18, (255, 205, 85, 255))
    mn.save("sprites/landmark_mine.png")

    # 8. Notice Board (24x28)
    nb = Canvas(24, 28)
    nb.ellipse(12, 25, 9, 2.5, (20, 18, 16, 95))
    # Support posts
    nb.rect(4, 8, 3, 18, OUTLINE)
    nb.rect(5, 9, 1, 16, WOOD_MID)
    nb.rect(17, 8, 3, 18, OUTLINE)
    nb.rect(18, 9, 1, 16, WOOD_MID)
    # Main wooden board frame
    nb.rect(2, 6, 20, 15, OUTLINE)
    nb.rect(3, 7, 18, 13, WOOD_MID)
    nb.rect(4, 8, 16, 11, WOOD_DARK)
    # Small shingled roof cap
    nb.rect(1, 3, 22, 4, OUTLINE)
    nb.rect(2, 4, 20, 2, WOOD_LIGHT)
    nb.hline(2, 3, 20, WOOD_HIGH)
    # Three pinned parchment notes
    # Left note
    nb.rect(5, 9, 5, 7, PARCHMENT)
    nb.hline(6, 11, 3, WOOD_MID)
    nb.hline(6, 13, 2, PARCHMENT_SHADE)
    nb.px(7, 9, (214, 58, 56, 255))
    # Center-top note
    nb.rect(11, 9, 4, 5, PARCHMENT_SHADE)
    nb.rect(11, 9, 4, 4, PARCHMENT)
    nb.hline(12, 11, 2, WOOD_MID)
    nb.px(13, 9, (246, 202, 68, 255))
    # Right note
    nb.rect(15, 11, 4, 6, PARCHMENT)
    nb.hline(16, 13, 2, WOOD_MID)
    nb.hline(16, 15, 2, PARCHMENT_SHADE)
    nb.px(17, 11, (72, 156, 224, 255))
    # Bottom wooden ledge
    nb.hline(3, 19, 18, WOOD_HIGH)
    nb.save("sprites/landmark_notice_board.png")


def gen_particles_and_lights() -> None:
    # Rain (4x10)
    r = Canvas(4, 10)
    for i in range(8):
        r.px(3 - i // 3, 1 + i, (190, 228, 255, 210))
    r.save("sprites/particle_rain.png")

    # Snow (8x8)
    s = Canvas(8, 8)
    s.ellipse(4, 4, 2.5, 2.5, (245, 250, 255, 220))
    s.save("sprites/particle_snow.png")

    # Leaf (8x8)
    lf = Canvas(8, 8)
    lf.ellipse(4, 4, 3.0, 1.8, (238, 164, 82, 230))
    lf.save("sprites/particle_leaf.png")

    # Firefly / Dust (8x8)
    ff = Canvas(8, 8)
    ff.ellipse(4, 4, 3.2, 3.2, (255, 242, 160, 110))
    ff.ellipse(4, 4, 1.6, 1.6, (255, 252, 220, 240))
    ff.save("sprites/particle_firefly.png")

    # Tile Cursor (16x16 organic corner brackets)
    tc = Canvas(16, 16)
    col = (255, 248, 205, 235)
    for cx, cy, dx, dy in [(0, 0, 1, 1), (15, 0, -1, 1), (0, 15, 1, -1), (15, 15, -1, -1)]:
        for k in range(4):
            tc.px(cx + dx * k, cy, col)
            tc.px(cx, cy + dy * k, col)
    tc.save("sprites/tile_cursor.png")

    # Radial PointLight2D glow (64x64)
    lg = Canvas(64, 64)
    for y in range(64):
        for x in range(64):
            d = math.hypot(x - 31.5, y - 31.5) / 31.5
            if d < 1.0:
                a = int((1.0 - d) ** 2 * 255)
                lg.px(x, y, (255, 255, 255, a))
    lg.save("sprites/light_glow.png")


def gen_ui_9slice() -> None:
    # 24x24 Dark Wood Panel (9-slice margin = 6, interior #3B2314 for >=7:1 AAA contrast with WoodLabel #FCF5E0 / #F7DF84)
    WOOD_PANEL_BORDER = (38, 21, 11, 255)      # #26150B
    WOOD_PANEL_HIGHLIGHT = (90, 57, 33, 255)   # #5A3921
    WOOD_PANEL_TRIM = (120, 74, 40, 255)       # #784A28
    WOOD_PANEL_INTERIOR = (59, 35, 20, 255)    # #3B2314
    p = Canvas(24, 24)
    p.rect(0, 0, 24, 24, WOOD_PANEL_BORDER)
    p.rect(1, 1, 22, 22, WOOD_PANEL_HIGHLIGHT)
    p.rect(2, 2, 20, 20, WOOD_PANEL_TRIM)
    p.rect(4, 4, 16, 16, WOOD_PANEL_BORDER)
    p.rect(5, 5, 14, 14, WOOD_PANEL_INTERIOR)
    p.hline(5, 5, 14, WOOD_PANEL_HIGHLIGHT)
    p.save("ui/panel_wood_9slice.png")

    # 24x24 Parchment inner panel
    pp = Canvas(24, 24)
    pp.rect(0, 0, 24, 24, WOOD_MID)
    pp.rect(2, 2, 20, 20, PARCHMENT_SHADE)
    pp.rect(3, 3, 18, 18, PARCHMENT)
    pp.save("ui/panel_parchment_9slice.png")

    # 24x24 Wood Button Normal & Pressed
    for name, top_c, mid_c, bot_c in [
        ("ui/button_wood_9slice.png", WOOD_HIGH, WOOD_LIGHT, WOOD_MID),
        ("ui/button_wood_pressed_9slice.png", WOOD_DARK, WOOD_MID, WOOD_LIGHT),
    ]:
        b = Canvas(24, 24)
        b.rect(0, 0, 24, 24, WOOD_DARK)
        b.rect(1, 1, 22, 22, mid_c)
        b.hline(2, 2, 20, top_c)
        b.hline(2, 21, 20, bot_c)
        b.save(name)

    # 20x20 Slot Frame
    sf = Canvas(20, 20)
    sf.rect(0, 0, 20, 20, WOOD_DARK)
    sf.rect(1, 1, 18, 18, WOOD_MID)
    sf.rect(3, 3, 14, 14, PARCHMENT_SHADE)
    sf.save("ui/slot_frame_9slice.png")

    # Joystick base (64x64) & knob (32x32)
    jb = Canvas(64, 64)
    for y in range(64):
        for x in range(64):
            d = math.hypot(x - 31.5, y - 31.5)
            if 27.0 <= d <= 30.5:
                jb.px(x, y, (245, 230, 200, 150))
            elif d < 27.0:
                jb.px(x, y, (42, 29, 23, 65))
    jb.save("ui/joystick_base.png")

    jk = Canvas(32, 32)
    jk.ellipse(16, 16, 13, 13, WOOD_DARK)
    jk.ellipse(16, 16, 11, 11, WOOD_LIGHT)
    jk.ellipse(14, 14, 7, 7, PARCHMENT)
    jk.save("ui/joystick_knob.png")


def gen_animals_and_decor() -> None:
    # 8 cols x 6 rows of 16x16 = 128x96
    c = Canvas(128, 96)
    CREAM = (248, 240, 224, 255)
    CREAM_SHADE = (224, 210, 186, 255)
    COMB = (214, 68, 56, 255)
    BEAK = (238, 168, 52, 255)
    COW_SPOT = (64, 46, 38, 255)
    COW_NOSE = (236, 174, 164, 255)
    GOLD = (246, 202, 68, 255)
    GOLD_LIGHT = (255, 236, 148, 255)
    HAY = (226, 184, 72, 255)
    HAY_DARK = (178, 134, 44, 255)
    STONE_L = (178, 174, 166, 255)
    STONE_M = (138, 134, 128, 255)
    STONE_D = (96, 92, 88, 255)
    HEART = (228, 72, 92, 255)
    HEART_HI = (252, 168, 178, 255)

    def draw_chicken(ox: int, oy: int, step: int) -> None:
        c.ellipse(ox + 8, oy + 10, 4.5, 3.5, OUTLINE)
        c.ellipse(ox + 8, oy + 10, 3.6, 2.7, CREAM)
        c.ellipse(ox + 8, oy + 11, 2.6, 1.5, CREAM_SHADE)
        c.ellipse(ox + 10, oy + 6, 2.5, 2.2, OUTLINE)
        c.ellipse(ox + 10, oy + 6, 1.8, 1.6, CREAM)
        c.rect(ox + 9, oy + 3, 3, 2, COMB)
        c.px(ox + 13, oy + 6, BEAK)
        c.px(ox + 11, oy + 5, OUTLINE)
        c.rect(ox + 6, oy + 9, 3, 2, CREAM_SHADE)
        lx1 = ox + (6 if step == 0 else 5)
        lx2 = ox + (10 if step == 0 else 11)
        c.vline(lx1, oy + 13, 2, BEAK)
        c.vline(lx2, oy + 13, 2, BEAK)

    def draw_cow(ox: int, oy: int, step: int) -> None:
        c.rect(ox + 2, oy + 6, 11, 7, OUTLINE)
        c.rect(ox + 3, oy + 7, 9, 5, CREAM)
        c.rect(ox + 4, oy + 8, 3, 3, COW_SPOT)
        c.rect(ox + 8, oy + 7, 2, 2, COW_SPOT)
        c.rect(ox + 10, oy + 4, 5, 5, OUTLINE)
        c.rect(ox + 11, oy + 5, 3, 3, CREAM)
        c.rect(ox + 11, oy + 8, 3, 2, COW_NOSE)
        c.px(ox + 12, oy + 6, OUTLINE)
        c.px(ox + 10, oy + 3, PARCHMENT)
        c.px(ox + 14, oy + 3, PARCHMENT)
        c.vline(ox + (4 if step != 1 else 3), oy + 13, 2, COW_SPOT)
        c.vline(ox + (10 if step != 2 else 11), oy + 13, 2, COW_SPOT)

    # Row 0: Chicken(0..2), Cow(3..5), Heart(6), Sparkle(7)
    for s in range(3):
        draw_chicken(s * 16, 0, s)
        draw_cow((3 + s) * 16, 0, s)
    hx, hy = 6 * 16, 0
    for dx, dy in [(5, 5), (6, 4), (7, 5), (9, 5), (10, 4), (11, 5)]:
        c.px(hx + dx, hy + dy, HEART)
    c.rect(hx + 5, hy + 6, 7, 3, HEART)
    c.rect(hx + 6, hy + 9, 5, 2, HEART)
    c.rect(hx + 7, hy + 11, 3, 1, HEART)
    c.px(hx + 8, hy + 12, HEART)
    c.px(hx + 6, hy + 6, HEART_HI)
    sx, sy = 7 * 16, 0
    c.vline(sx + 8, sy + 3, 10, GOLD)
    c.hline(sx + 3, sy + 8, 10, GOLD)
    c.rect(sx + 7, sy + 7, 3, 3, GOLD_LIGHT)

    # Row 1: Egg(0), Golden Egg(1), Milk(2), Golden Milk(3), Hay(4), Trough Empty(5), Trough Filled(6), Post(7)
    for idx, (col_b, col_l) in enumerate([(CREAM, (255, 255, 255, 255)), (GOLD, GOLD_LIGHT)]):
        ox = idx * 16
        c.ellipse(ox + 8, 16 + 9, 4.2, 5.2, OUTLINE)
        c.ellipse(ox + 8, 16 + 9, 3.2, 4.2, col_b)
        c.px(ox + 7, 16 + 7, col_l)
        c.px(ox + 7, 16 + 8, col_l)
    for idx, (col_b, col_l) in enumerate([(CREAM, (214, 236, 250, 255)), (GOLD, GOLD_LIGHT)]):
        ox = (2 + idx) * 16
        c.rect(ox + 5, 16 + 4, 6, 10, OUTLINE)
        c.rect(ox + 6, 16 + 5, 4, 8, col_b)
        c.rect(ox + 6, 16 + 3, 4, 2, WOOD_MID)
        c.hline(ox + 6, 16 + 8, 4, col_l)
    # Hay bundle (4,1)
    ox = 4 * 16
    c.rect(ox + 2, 16 + 5, 12, 8, OUTLINE)
    c.rect(ox + 3, 16 + 6, 10, 6, HAY)
    c.hline(ox + 3, 16 + 9, 10, HAY_DARK)
    c.vline(ox + 6, 16 + 6, 6, WOOD_MID)
    c.vline(ox + 10, 16 + 6, 6, WOOD_MID)
    # Trough empty (5,1) & filled (6,1)
    for filled in (0, 1):
        ox = (5 + filled) * 16
        c.rect(ox + 1, 16 + 6, 14, 8, WOOD_DARK)
        c.rect(ox + 2, 16 + 7, 12, 6, WOOD_MID)
        c.rect(ox + 3, 16 + 8, 10, 3, HAY if filled else WOOD_DARK)
        if filled:
            c.hline(ox + 4, 16 + 9, 8, GOLD_LIGHT)
    # Pasture fence post (7,1)
    ox = 7 * 16
    c.rect(ox + 6, 16 + 3, 4, 12, WOOD_DARK)
    c.rect(ox + 7, 16 + 4, 2, 10, WOOD_LIGHT)

    # Row 2: Lantern(0), StonePath(1), Fence(2), FlowerPot(3), Bench(4), CoopSign(5), Shadow(6)
    # Lantern (0,2)
    ox, oy = 0, 32
    c.rect(ox + 6, oy + 2, 4, 13, OUTLINE)
    c.rect(ox + 7, oy + 7, 2, 7, WOOD_MID)
    c.rect(ox + 4, oy + 3, 8, 5, OUTLINE)
    c.rect(ox + 5, oy + 4, 6, 3, GOLD_LIGHT)
    c.hline(ox + 5, oy + 2, 6, STONE_D)
    # Stone path (1,2)
    ox = 16
    c.rect(ox + 1, oy + 1, 14, 14, GRASS_DARK)
    c.rect(ox + 2, oy + 2, 6, 5, STONE_M)
    c.rect(ox + 3, oy + 3, 4, 3, STONE_L)
    c.rect(ox + 9, oy + 3, 5, 5, STONE_M)
    c.rect(ox + 10, oy + 4, 3, 3, STONE_L)
    c.rect(ox + 3, oy + 9, 6, 5, STONE_M)
    c.rect(ox + 4, oy + 10, 4, 3, STONE_L)
    c.rect(ox + 10, oy + 9, 4, 4, STONE_D)
    # Wooden fence (2,2)
    ox = 32
    c.rect(ox + 2, oy + 3, 4, 12, WOOD_DARK)
    c.rect(ox + 10, oy + 3, 4, 12, WOOD_DARK)
    c.rect(ox + 3, oy + 4, 2, 10, WOOD_LIGHT)
    c.rect(ox + 11, oy + 4, 2, 10, WOOD_LIGHT)
    c.rect(ox + 1, oy + 6, 14, 3, WOOD_MID)
    c.rect(ox + 1, oy + 10, 14, 3, WOOD_MID)
    # Flower pot (3,2)
    ox = 48
    c.rect(ox + 4, oy + 9, 8, 6, OUTLINE)
    c.rect(ox + 5, oy + 10, 6, 4, (176, 92, 54, 255))
    c.rect(ox + 4, oy + 8, 8, 2, (206, 114, 68, 255))
    c.rect(ox + 6, oy + 5, 4, 4, GRASS_BASE)
    c.rect(ox + 5, oy + 3, 3, 3, HEART)
    c.rect(ox + 9, oy + 4, 3, 3, GOLD)
    # Wooden bench (4,2)
    ox = 64
    c.rect(ox + 1, oy + 6, 14, 8, WOOD_DARK)
    c.rect(ox + 2, oy + 7, 12, 3, WOOD_HIGH)
    c.rect(ox + 2, oy + 11, 2, 4, WOOD_MID)
    c.rect(ox + 12, oy + 11, 2, 4, WOOD_MID)
    # Coop sign (5,2)
    ox = 80
    c.rect(ox + 3, oy + 3, 10, 8, WOOD_DARK)
    c.rect(ox + 4, oy + 4, 8, 6, PARCHMENT)
    c.rect(ox + 7, oy + 11, 2, 4, WOOD_MID)
    # Contact shadow (6,2)
    c.ellipse(6 * 16 + 8, oy + 11, 6.0, 2.5, (20, 14, 10, 95))

    # Row 3: Festival bunting(0..2), Fest Lantern(3), Trophies(4..7)
    oy = 48
    bunting_cols = [(228, 72, 92, 255), GOLD, (76, 168, 224, 255), GRASS_LIGHT]
    for seg in range(3):
        ox = seg * 16
        c.hline(ox, oy + 3, 16, WOOD_DARK)
        for f in range(4):
            fx = ox + f * 4 + 1
            col = bunting_cols[(seg + f) % len(bunting_cols)]
            c.rect(fx, oy + 4, 3, 4, col)
            c.px(fx + 1, oy + 8, col)
    # Fest lantern (3,3)
    ox = 3 * 16
    c.ellipse(ox + 8, oy + 8, 5, 6, OUTLINE)
    c.ellipse(ox + 8, oy + 8, 4, 5, (238, 88, 72, 255))
    c.hline(ox + 5, oy + 8, 6, GOLD_LIGHT)
    # Trophies (4..7,3)
    trophy_cols = [GRASS_LIGHT, GOLD, (226, 124, 52, 255), (144, 208, 246, 255)]
    for t_idx, t_col in enumerate(trophy_cols):
        ox = (4 + t_idx) * 16
        c.rect(ox + 4, oy + 3, 8, 6, OUTLINE)
        c.rect(ox + 5, oy + 4, 6, 4, t_col)
        c.rect(ox + 7, oy + 9, 2, 3, GOLD)
        c.rect(ox + 5, oy + 12, 6, 2, WOOD_DARK)

    # Row 4 (y=64): Spirit Fox(0..2), Slime(3..5), Mood Hungry(6), Mood Pet(7)
    FOX_OUTLINE = (32, 68, 92, 255)
    FOX_BODY = (232, 250, 255, 255)
    FOX_CYAN = (104, 224, 248, 255)
    FOX_GLOW = (176, 244, 255, 255)
    for s in range(3):
        ox, oy = s * 16, 64
        # Tail (fluffy, wagging by step)
        ty = oy + (7 if s == 1 else 8)
        c.ellipse(ox + 3, ty, 2.5, 2.2, FOX_OUTLINE)
        c.ellipse(ox + 3, ty, 1.8, 1.5, FOX_CYAN)
        c.px(ox + 2, ty - 1, FOX_GLOW)
        # Body
        c.ellipse(ox + 8, oy + 10, 4.2, 2.8, FOX_OUTLINE)
        c.ellipse(ox + 8, oy + 10, 3.2, 2.0, FOX_BODY)
        c.hline(ox + 6, oy + 11, 4, FOX_CYAN)
        # Head + pointed ears
        c.ellipse(ox + 11, oy + 6, 3.0, 2.6, FOX_OUTLINE)
        c.ellipse(ox + 11, oy + 6, 2.2, 1.8, FOX_BODY)
        c.vline(ox + 9, oy + 2, 3, FOX_OUTLINE)
        c.px(ox + 9, oy + 3, FOX_CYAN)
        c.vline(ox + 12, oy + 2, 3, FOX_OUTLINE)
        c.px(ox + 12, oy + 3, FOX_CYAN)
        c.px(ox + 12, oy + 6, FOX_OUTLINE)  # eye
        c.px(ox + 14, oy + 7, FOX_CYAN)     # snout tip
        # Legs
        lx1 = ox + (6 if s == 0 else (5 if s == 1 else 7))
        lx2 = ox + (10 if s == 0 else (11 if s == 1 else 9))
        c.vline(lx1, oy + 13, 2, FOX_CYAN)
        c.vline(lx2, oy + 13, 2, FOX_CYAN)

    # Slime(3..5, y=64): 3 squash-and-stretch bounce frames
    SLIME_OUT = (28, 86, 44, 255)
    SLIME_BODY = (88, 214, 112, 255)
    SLIME_SHADE = (54, 168, 78, 255)
    SLIME_HI = (188, 252, 198, 255)
    slime_shapes = [
        (8, 11, 5.5, 3.2),  # Frame 0: squashed wide
        (8, 10, 4.6, 4.0),  # Frame 1: normal round
        (8, 8, 3.8, 5.0),   # Frame 2: stretched tall bounce
    ]
    for s, (cx, cy, rx, ry) in enumerate(slime_shapes):
        ox, oy = (3 + s) * 16, 64
        c.ellipse(ox + cx, oy + cy, rx, ry, SLIME_OUT)
        c.ellipse(ox + cx, oy + cy, rx - 1.0, ry - 0.9, SLIME_BODY)
        c.hline(ox + cx - 2, oy + cy + int(ry) - 2, 5, SLIME_SHADE)
        c.px(ox + cx - 2, oy + cy - int(ry * 0.4), SLIME_HI)
        c.px(ox + cx - 1, oy + cy - int(ry * 0.4) - 1, SLIME_HI)
        c.px(ox + cx - 2, oy + cy, SLIME_OUT)
        c.px(ox + cx + 2, oy + cy, SLIME_OUT)

    def draw_mood_bubble(ox: int, oy: int) -> None:
        c.rect(ox + 2, oy + 2, 12, 10, OUTLINE)
        c.rect(ox + 3, oy + 3, 10, 8, (252, 246, 232, 255))
        c.rect(ox + 6, oy + 12, 4, 2, OUTLINE)
        c.rect(ox + 7, oy + 11, 2, 2, (252, 246, 232, 255))

    # Mood Hungry (6,4): bubble + golden hay
    draw_mood_bubble(6 * 16, 64)
    ox, oy = 6 * 16, 64
    c.rect(ox + 5, oy + 5, 6, 4, HAY)
    c.hline(ox + 5, oy + 7, 6, HAY_DARK)

    # Mood Needs Petting (7,4): bubble + pink heart
    draw_mood_bubble(7 * 16, 64)
    ox, oy = 7 * 16, 64
    c.px(ox + 6, oy + 5, HEART)
    c.px(ox + 9, oy + 5, HEART)
    c.rect(ox + 5, oy + 6, 6, 2, HEART)
    c.rect(ox + 6, oy + 8, 4, 1, HEART)
    c.rect(ox + 7, oy + 9, 2, 1, HEART)

    # Row 5 (y=80): Mood Produce Ready (0,5): bubble + golden sparkle
    draw_mood_bubble(0, 80)
    c.vline(8, 80 + 4, 6, GOLD)
    c.hline(5, 80 + 7, 6, GOLD)
    c.rect(7, 80 + 6, 2, 2, GOLD_LIGHT)

    c.save("sprites/animals_and_decor.png")


def _draw_scaled_grid(grid_w: int, grid_h: int, scale: int, draw_fn) -> Canvas:
    small = Canvas(grid_w, grid_h)
    draw_fn(small)
    out = Canvas(grid_w * scale, grid_h * scale)
    for gy in range(grid_h):
        for gx in range(grid_w):
            idx = (gy * grid_w + gx) * 4
            col = (small.buf[idx], small.buf[idx + 1], small.buf[idx + 2], small.buf[idx + 3])
            if col[3] == 0:
                continue
            out.rect(gx * scale, gy * scale, scale, scale, col)
    return out


def _draw_farmhouse_emblem(c: Canvas, ox: int, oy: int) -> None:
    # 24x24 cozy farmhouse + sprout/turnip emblem at (ox, oy)
    ROOF_D = (146, 44, 38, 255)
    ROOF_M = (196, 66, 52, 255)
    ROOF_L = (224, 96, 72, 255)
    WALL_L = (248, 228, 192, 255)
    WALL_S = (224, 196, 152, 255)
    WIN_G = (255, 224, 112, 255)
    TURNIP_B = (248, 240, 212, 255)
    TURNIP_S = (218, 200, 168, 255)
    TURNIP_TOP = (214, 152, 198, 255)

    # Contact shadow
    c.ellipse(ox + 12, oy + 21, 9.5, 2.2, (32, 46, 24, 130))

    # Chimney
    c.rect(ox + 16, oy + 2, 3, 5, OUTLINE)
    c.rect(ox + 17, oy + 3, 1, 3, (176, 108, 86, 255))
    c.px(ox + 17, oy + 1, (244, 244, 240, 200))
    c.px(ox + 18, oy + 0, (244, 244, 240, 150))

    # Pitched cozy roof
    for row in range(7):
        w = 8 + row * 2
        rx = ox + 12 - w // 2
        ry = oy + 4 + row
        c.hline(rx - 1, ry, w + 2, OUTLINE)
        col = ROOF_L if row < 2 else (ROOF_M if row < 5 else ROOF_D)
        c.hline(rx, ry, w, col)
    c.hline(ox + 3, oy + 11, 18, OUTLINE)

    # Timber walls
    c.rect(ox + 5, oy + 11, 14, 10, OUTLINE)
    c.rect(ox + 6, oy + 12, 12, 8, WALL_L)
    c.hline(ox + 6, oy + 12, 12, WALL_S)
    c.vline(ox + 6, oy + 12, 8, WOOD_MID)
    c.vline(ox + 17, oy + 12, 8, WOOD_MID)

    # Door & warm glowing window
    c.rect(ox + 10, oy + 14, 4, 6, WOOD_DARK)
    c.rect(ox + 11, oy + 15, 2, 5, WOOD_LIGHT)
    c.px(ox + 12, oy + 17, (255, 214, 82, 255))
    c.rect(ox + 7, oy + 14, 2, 3, WOOD_DARK)
    c.rect(ox + 7, oy + 14, 2, 2, WIN_G)
    c.rect(ox + 15, oy + 14, 2, 3, WOOD_DARK)
    c.rect(ox + 15, oy + 14, 2, 2, WIN_G)

    # Cozy sprout + turnip badge on bottom-right foreground
    c.rect(ox + 16, oy + 16, 5, 5, OUTLINE)
    c.rect(ox + 17, oy + 17, 3, 3, TURNIP_B)
    c.px(ox + 19, oy + 19, TURNIP_S)
    c.hline(ox + 17, oy + 17, 3, TURNIP_TOP)
    c.vline(ox + 18, oy + 13, 3, GRASS_DEEP)
    c.rect(ox + 16, oy + 13, 2, 2, GRASS_LIGHT)
    c.rect(ox + 19, oy + 12, 2, 2, GRASS_LIGHT)


def _draw_pixel_text(c: Canvas, text: str, ox: int, oy: int, fg: tuple, shadow: tuple) -> int:
    FONT_5X7 = {
        "C": ["01110", "10001", "10000", "10000", "10000", "10001", "01110"],
        "O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
        "Z": ["11111", "00001", "00010", "00100", "01000", "10000", "11111"],
        "Y": ["10001", "10001", "01010", "00100", "00100", "00100", "00100"],
        "F": ["11111", "10000", "10000", "11110", "10000", "10000", "10000"],
        "A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
        "R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
        "M": ["10001", "11011", "10101", "10101", "10001", "10001", "10001"],
        " ": ["000", "000", "000", "000", "000", "000", "000"],
    }
    cx = ox
    for ch in text:
        glyph = FONT_5X7.get(ch, FONT_5X7[" "])
        for ry, row in enumerate(glyph):
            for rx, bit in enumerate(row):
                if bit == "1":
                    c.px(cx + rx + 1, oy + ry + 1, shadow)
        for ry, row in enumerate(glyph):
            for rx, bit in enumerate(row):
                if bit == "1":
                    c.px(cx + rx, oy + ry, fg)
        cx += len(glyph[0]) + 2
    return cx - ox


def gen_adaptive_mono_icon() -> None:
    """Generate Android 13+ 432x432 white-on-transparent monochrome silhouette icon inside the 66% safe zone."""
    WHITE = (255, 255, 255, 255)

    # 48x48 grid * 9 = 432x432; safe zone 66% center is 9..38, silhouette strictly inside 12..35
    def draw_adaptive_mono(c: Canvas) -> None:
        ox, oy = 12, 13

        # Chimney & cozy smoke puffs
        c.rect(ox + 16, oy + 2, 3, 5, WHITE)
        c.px(ox + 17, oy + 0, WHITE)
        c.px(ox + 18, oy + 0, WHITE)

        # Pitched roof silhouette
        for row in range(7):
            w = 8 + row * 2
            rx = ox + 12 - w // 2
            ry = oy + 4 + row
            c.hline(rx - 1, ry, w + 2, WHITE)

        # Timber walls separated from eaves by a crisp 1px transparent roofline groove at oy + 11
        c.rect(ox + 5, oy + 12, 11, 9, WHITE)

        # Transparent cutouts for doorway & twin windows so silhouette stays legible at small launcher sizes
        c.clear_rect(ox + 9, oy + 15, 3, 6)
        c.clear_rect(ox + 6, oy + 14, 2, 2)
        c.clear_rect(ox + 13, oy + 14, 2, 2)

        # Separated sprout & turnip emblem on bottom-right (1px transparent moat at ox + 16)
        c.rect(ox + 18, oy + 16, 3, 5, WHITE)
        c.rect(ox + 17, oy + 17, 5, 3, WHITE)
        c.vline(ox + 19, oy + 13, 3, WHITE)
        c.rect(ox + 17, oy + 13, 2, 2, WHITE)
        c.rect(ox + 20, oy + 12, 2, 2, WHITE)

    _draw_scaled_grid(48, 48, 9, draw_adaptive_mono).save("icons/icon_adaptive_mono_432.png")


def gen_icons_and_splash() -> None:
    SKY_TOP = (106, 184, 224, 255)
    SKY_MID = (168, 214, 228, 255)
    SKY_HORIZON = (242, 220, 164, 255)
    SUN_GLOW = (255, 236, 148, 255)

    def paint_bg(c: Canvas, w: int, h: int) -> None:
        horizon_y = int(h * 0.56)
        for y in range(h):
            for x in range(w):
                ht = hash2(x, y, 404)
                if y < horizon_y:
                    t = y / max(1, horizon_y)
                    col = SKY_TOP if t < 0.45 else (SKY_MID if t < 0.8 else SKY_HORIZON)
                    if 6 <= x <= 13 and 5 <= y <= 10 and (x + y) % 3 != 0:
                        col = SUN_GLOW
                    elif ht > 244 and y < horizon_y - 3:
                        col = (248, 246, 238, 255)
                    c.px(x, y, col)
                else:
                    if y == horizon_y:
                        c.px(x, y, GRASS_LIGHT)
                    elif ht < 34:
                        c.px(x, y, GRASS_DARK)
                    elif ht > 224:
                        c.px(x, y, GRASS_LIGHT)
                    else:
                        c.px(x, y, GRASS_BASE)
        # Small daisies in meadow foreground
        for fx, fy in [(int(w * 0.18), int(h * 0.78)), (int(w * 0.82), int(h * 0.74)), (int(w * 0.28), int(h * 0.88))]:
            c.px(fx, fy, (255, 222, 82, 255))
            c.px(fx - 1, fy, (255, 248, 226, 255))
            c.px(fx + 1, fy, (255, 248, 226, 255))
            c.px(fx, fy - 1, (255, 248, 226, 255))

    # 1. icon_main_192.png (32x32 grid * 6 = 192x192)
    def draw_main_icon(c: Canvas) -> None:
        paint_bg(c, 32, 32)
        _draw_farmhouse_emblem(c, 4, 4)
        # Subtle warm border frame
        for i in range(32):
            c.px(i, 0, WOOD_DARK)
            c.px(i, 31, WOOD_DARK)
            c.px(0, i, WOOD_DARK)
            c.px(31, i, WOOD_DARK)
        for i in range(1, 31):
            c.px(i, 1, WOOD_LIGHT)
            c.px(i, 30, WOOD_MID)
            c.px(1, i, WOOD_LIGHT)
            c.px(30, i, WOOD_MID)

    _draw_scaled_grid(32, 32, 6, draw_main_icon).save("icons/icon_main_192.png")

    # 2. icon_adaptive_fg_432.png (48x48 grid * 9 = 432x432)
    # Safe zone 66% center is 9..38; emblem occupies 12..35 (strictly centered inside safe zone)
    def draw_adaptive_fg(c: Canvas) -> None:
        _draw_farmhouse_emblem(c, 12, 12)

    _draw_scaled_grid(48, 48, 9, draw_adaptive_fg).save("icons/icon_adaptive_fg_432.png")

    # 3. icon_adaptive_bg_432.png (48x48 grid * 9 = 432x432)
    def draw_adaptive_bg(c: Canvas) -> None:
        paint_bg(c, 48, 48)

    _draw_scaled_grid(48, 48, 9, draw_adaptive_bg).save("icons/icon_adaptive_bg_432.png")

    # 3b. icon_adaptive_mono_432.png (48x48 grid * 9 = 432x432, Android 13+ monochrome silhouette)
    gen_adaptive_mono_icon()

    # 4. boot_splash.png (160x90 grid * 3 = 480x270)
    SPLASH_BG = (46, 69, 39, 255)

    def draw_boot_splash(c: Canvas) -> None:
        c.rect(0, 0, 160, 90, SPLASH_BG)
        # Subtle warm meadow vignette dots
        for y in range(90):
            for x in range(160):
                h = hash2(x, y, 777)
                if h > 246:
                    c.px(x, y, (62, 92, 50, 255))
        # Cozy parchment/wood emblem plaque centered
        c.rect(28, 16, 104, 58, WOOD_DARK)
        c.rect(29, 17, 102, 56, WOOD_MID)
        c.rect(31, 19, 98, 52, WOOD_HIGH)
        c.rect(33, 21, 94, 48, PARCHMENT)
        c.hline(33, 68, 94, PARCHMENT_SHADE)
        # Farmhouse emblem centered near top of plaque
        _draw_farmhouse_emblem(c, 68, 23)
        # Pixel title text "COZY FARM" centered below emblem
        text_w = _draw_pixel_text(Canvas(1, 1), "COZY FARM", 0, 0, WOOD_DARK, WOOD_DARK)
        tx = (160 - text_w) // 2 + 1
        _draw_pixel_text(c, "COZY FARM", tx, 52, (98, 52, 22, 255), (212, 184, 138, 255))
        # Decorative meadow bar
        c.hline(48, 62, 64, GRASS_BASE)
        c.hline(52, 63, 56, GRASS_DARK)
        c.px(44, 55, (255, 222, 96, 255))
        c.px(115, 55, (255, 222, 96, 255))

    _draw_scaled_grid(160, 90, 3, draw_boot_splash).save("icons/boot_splash.png")


def gen_mine_and_kitchen() -> None:
    """Generate unified 192x96 spritesheet for house upgrades (Lv2/Lv3), 10 cooking dishes, and mine tiles/gems."""
    c = Canvas(192, 96)

    # --- 1. Farmhouse Lv2 (0, 0, 48, 48): matching landmark_house.png footprint + cozy chimney & smoke ---
    c.ellipse(24, 43, 20, 4, (20, 18, 16, 95))
    # Stone foundation + parchment walls
    c.rect(5, 20, 38, 22, OUTLINE)
    c.rect(6, 21, 36, 20, PARCHMENT)
    c.rect(6, 37, 36, 4, (124, 120, 114, 255))
    c.rect(6, 21, 3, 16, WOOD_MID)
    c.rect(39, 21, 3, 16, WOOD_MID)
    # Brick chimney on right side + subtle smoke
    c.rect(34, 4, 6, 14, OUTLINE)
    c.rect(35, 5, 4, 12, (158, 72, 56, 255))
    c.hline(34, 4, 6, (110, 48, 38, 255))
    c.ellipse(37, 2, 2, 1.5, (235, 235, 240, 160))
    c.ellipse(39, 0, 1.5, 1, (235, 235, 240, 110))
    # Warm tiled roof
    for ry in range(17):
        inset = max(0, 14 - ry)
        c.hline(3 + inset, 5 + ry, 42 - inset * 2, (176, 68, 52, 255) if ry % 3 != 0 else (138, 48, 38, 255))
    c.hline(17, 5, 14, (218, 102, 78, 255))
    # Door + porch step
    c.rect(19, 28, 10, 13, WOOD_DARK)
    c.rect(20, 29, 8, 12, WOOD_LIGHT)
    c.px(26, 35, (245, 212, 88, 255))
    # Glowing windows (left + right)
    for wx in (10, 31):
        c.rect(wx, 26, 6, 6, WOOD_DARK)
        c.rect(wx + 1, 27, 4, 4, (255, 224, 120, 255))

    # --- 2. Villa Lv3 (48, 0, 48, 48): wide roof + stone-trimmed villa + flower window boxes ---
    ox = 48
    c.ellipse(ox + 24, 43, 22, 4, (20, 18, 16, 95))
    c.rect(ox + 3, 19, 42, 23, OUTLINE)
    c.rect(ox + 4, 20, 40, 21, (248, 238, 216, 255))
    c.rect(ox + 4, 37, 40, 4, (112, 114, 122, 255))
    c.rect(ox + 4, 20, 3, 17, WOOD_DARK)
    c.rect(ox + 41, 20, 3, 17, WOOD_DARK)
    # Stone chimney + smoke
    c.rect(ox + 35, 3, 6, 14, OUTLINE)
    c.rect(ox + 36, 4, 4, 12, (132, 134, 142, 255))
    c.ellipse(ox + 38, 1, 2, 1.5, (240, 240, 248, 165))
    # Wide slate-blue/teal cozy villa roof with dormer accent
    for ry in range(18):
        inset = max(0, 13 - ry)
        c.hline(ox + 1 + inset, 4 + ry, 46 - inset * 2, (74, 112, 146, 255) if ry % 3 != 0 else (56, 86, 116, 255))
    c.hline(ox + 14, 4, 20, (114, 158, 194, 255))
    # Double arched door
    c.rect(ox + 18, 27, 12, 14, WOOD_DARK)
    c.rect(ox + 19, 28, 10, 13, WOOD_HIGH)
    c.vline(ox + 24, 28, 13, WOOD_DARK)
    c.px(ox + 22, 34, (245, 212, 88, 255))
    c.px(ox + 25, 34, (245, 212, 88, 255))
    # Windows + flower boxes
    for wx in (8, 33):
        c.rect(ox + wx, 24, 7, 6, WOOD_DARK)
        c.rect(ox + wx + 1, 25, 5, 4, (255, 228, 128, 255))
        c.rect(ox + wx - 1, 30, 9, 3, WOOD_MID)
        c.rect(ox + wx, 29, 7, 2, GRASS_BASE)
        c.px(ox + wx + 1, 29, (242, 92, 112, 255))
        c.px(ox + wx + 3, 29, (255, 218, 74, 255))
        c.px(ox + wx + 5, 29, (242, 92, 112, 255))

    # --- 3. Row 3 (y=48): 10 Cooking Dishes (16x16 each) ---
    def draw_bowl(bx: int, by: int, rim: tuple, fill: tuple, topping: tuple) -> None:
        c.ellipse(bx + 8, by + 11, 6, 3.5, OUTLINE)
        c.ellipse(bx + 8, by + 10, 5.5, 3, rim)
        c.ellipse(bx + 8, by + 8, 5, 2.5, fill)
        c.px(bx + 6, by + 8, topping)
        c.px(bx + 9, by + 7, topping)

    # 0: Warm Turnip Soup
    draw_bowl(0, 48, PARCHMENT, (244, 214, 142, 255), (120, 186, 82, 255))
    # 1: Farm Omelette
    c.ellipse(24, 57, 6, 3.5, OUTLINE)
    c.ellipse(24, 56, 5.5, 3, PARCHMENT)
    c.ellipse(24, 55, 4, 2, (248, 206, 68, 255))
    c.px(23, 54, (214, 92, 62, 255))
    # 2: Grilled Fish
    c.ellipse(40, 57, 6, 3.5, OUTLINE)
    c.ellipse(40, 56, 5.5, 3, PARCHMENT)
    c.ellipse(40, 56, 4, 2, (196, 134, 72, 255))
    c.px(36, 56, (168, 104, 48, 255))
    c.px(42, 55, (74, 40, 16, 255))
    # 3: Berry Jam Toast
    c.rect(51, 51, 10, 10, OUTLINE)
    c.rect(52, 52, 8, 8, (226, 176, 104, 255))
    c.rect(53, 53, 6, 6, (198, 54, 88, 255))
    c.px(55, 55, (248, 134, 158, 255))
    # 4: Mushroom Skewer
    for i in range(10):
        c.px(67 + i, 59 - i // 2, WOOD_MID)
    c.ellipse(70, 56, 2.5, 2, (186, 118, 72, 255))
    c.ellipse(74, 54, 2.5, 2, (124, 182, 72, 255))
    # 5: Golden Milk Pudding
    draw_bowl(80, 48, (238, 232, 224, 255), (252, 220, 96, 255), (208, 118, 42, 255))
    # 6: Veggie Stir-Fry
    draw_bowl(96, 48, WOOD_MID, (118, 178, 68, 255), (236, 118, 54, 255))
    # 7: Honey Herb Tea
    c.rect(116, 53, 8, 8, OUTLINE)
    c.rect(117, 54, 6, 6, PARCHMENT)
    c.rect(118, 54, 4, 2, (218, 164, 52, 255))
    c.rect(124, 55, 2, 4, OUTLINE)
    c.px(119, 51, (230, 240, 235, 180))
    # 8: Miner's Bento
    c.rect(130, 51, 12, 10, OUTLINE)
    c.rect(131, 52, 10, 8, WOOD_DARK)
    c.rect(132, 53, 4, 6, (246, 244, 236, 255))
    c.rect(137, 53, 3, 3, (214, 96, 62, 255))
    c.rect(137, 57, 3, 2, (112, 176, 68, 255))
    # 9: Hearty Stew
    draw_bowl(144, 48, (96, 92, 100, 255), (168, 76, 48, 255), (242, 198, 92, 255))

    # --- 4. Row 4 (y=64): Mine Tiles & Props (16x16 each) ---
    # 0: Cavern floor (0, 64)
    for y in range(16):
        for x in range(16):
            h = hash2(x, y, 301)
            col = (56, 54, 66, 255) if h < 45 else ((72, 70, 84, 255) if h > 220 else (64, 62, 75, 255))
            c.px(x, 64 + y, col)
    # 1: Cavern wall (16, 64)
    c.rect(16, 64, 16, 16, (44, 40, 52, 255))
    c.rect(17, 65, 14, 10, (74, 70, 86, 255))
    c.hline(16, 75, 16, (32, 28, 38, 255))
    # 2: Regular rock (32, 64)
    c.ellipse(40, 73, 6, 5, OUTLINE)
    c.ellipse(40, 72, 5, 4, (132, 134, 144, 255))
    c.ellipse(39, 71, 3, 2, (166, 168, 178, 255))
    # 3: Copper ore vein (48, 64)
    c.ellipse(56, 73, 6, 5, OUTLINE)
    c.ellipse(56, 72, 5, 4, (118, 118, 128, 255))
    for ox2, oy2 in [(53, 71), (57, 73), (58, 70)]:
        c.rect(ox2, oy2, 2, 2, (214, 122, 58, 255))
    # 4: Iron ore vein (64, 64)
    c.ellipse(72, 73, 6, 5, OUTLINE)
    c.ellipse(72, 72, 5, 4, (112, 114, 126, 255))
    for ox2, oy2 in [(69, 71), (73, 73), (74, 70)]:
        c.rect(ox2, oy2, 2, 2, (182, 206, 228, 255))
    # 5: Gold ore vein (80, 64)
    c.ellipse(88, 73, 6, 5, OUTLINE)
    c.ellipse(88, 72, 5, 4, (110, 108, 120, 255))
    for ox2, oy2 in [(85, 71), (89, 73), (90, 70)]:
        c.rect(ox2, oy2, 2, 2, (248, 212, 74, 255))
    # 6: Downward ladder (96, 64)
    c.rect(98, 66, 12, 12, (22, 18, 28, 255))
    c.vline(100, 66, 12, WOOD_LIGHT)
    c.vline(107, 66, 12, WOOD_LIGHT)
    for ry in (68, 72, 76):
        c.hline(100, ry, 8, WOOD_HIGH)
    # 7: Exit ladder (112, 64)
    c.vline(116, 65, 14, WOOD_HIGH)
    c.vline(123, 65, 14, WOOD_HIGH)
    for ry in (67, 71, 75):
        c.hline(116, ry, 8, PARCHMENT)
    # 8: Elevator shaft marker (128, 64)
    c.rect(130, 65, 12, 14, OUTLINE)
    c.rect(131, 66, 10, 12, (88, 92, 106, 255))
    c.rect(133, 68, 6, 8, (46, 50, 62, 255))
    c.px(136, 67, (248, 208, 78, 255))
    # 9: Wall torch sprite (144, 64)
    c.rect(151, 71, 2, 7, WOOD_MID)
    c.ellipse(152, 69, 2.5, 3, (255, 152, 42, 255))
    c.ellipse(152, 69, 1.5, 2, (255, 234, 120, 255))

    # --- 5. Row 5 (y=80): Gems, Ores & Coal (16x16 each) ---
    def draw_gem(gx: int, gy: int, dark: tuple, mid: tuple, hi: tuple) -> None:
        c.rect(gx + 5, gy + 3, 6, 10, OUTLINE)
        c.rect(gx + 4, gy + 5, 8, 6, OUTLINE)
        c.rect(gx + 5, gy + 5, 6, 6, mid)
        c.hline(gx + 6, gy + 4, 4, hi)
        c.hline(gx + 6, gy + 11, 4, dark)
        c.px(gx + 6, gy + 6, (255, 255, 255, 220))

    draw_gem(0, 80, (176, 186, 204, 255), (226, 234, 246, 255), (255, 255, 255, 255))   # Quartz
    draw_gem(16, 80, (118, 64, 168, 255), (174, 108, 224, 255), (222, 178, 252, 255))  # Amethyst
    draw_gem(32, 80, (156, 34, 52, 255), (224, 58, 82, 255), (255, 148, 162, 255))    # Ruby
    draw_gem(48, 80, (36, 128, 72, 255), (68, 194, 114, 255), (158, 242, 184, 255))   # Emerald

    def draw_ore(ox3: int, oy3: int, col: tuple, hi: tuple) -> None:
        c.ellipse(ox3 + 8, oy3 + 8, 5, 4.5, OUTLINE)
        c.ellipse(ox3 + 8, oy3 + 8, 4, 3.5, col)
        c.px(ox3 + 6, oy3 + 6, hi)
        c.px(ox3 + 7, oy3 + 6, hi)

    draw_ore(64, 80, (206, 114, 54, 255), (242, 164, 102, 255))   # Copper Ore
    draw_ore(80, 80, (156, 176, 198, 255), (214, 232, 248, 255))  # Iron Ore
    draw_ore(96, 80, (238, 192, 54, 255), (255, 238, 138, 255))   # Gold Ore
    draw_ore(112, 80, (44, 44, 52, 255), (92, 94, 108, 255))      # Coal

    c.save("sprites/mine_and_kitchen.png")


def gen_item_icons() -> None:
    """Generate cohesive 128x80 (8x5 of 16x16) CC0 item icon sheet for tools, seeds, bars, fish, foods & UI badges."""
    c = Canvas(128, 80)
    STEEL_D = (88, 96, 112, 255)
    STEEL_M = (146, 158, 178, 255)
    STEEL_L = (212, 224, 240, 255)
    GOLD = (246, 202, 68, 255)
    GOLD_L = (255, 238, 148, 255)
    GOLD_D = (184, 134, 32, 255)

    def diag_handle(ox: int, oy: int, start: int = 3, length: int = 10) -> None:
        for i in range(length):
            x = ox + start + i
            y = oy + 13 - i
            c.px(x, y, OUTLINE)
            c.px(x - 1, y, WOOD_MID)
            c.px(x, y - 1, WOOD_LIGHT)

    # --- Row 0 (y=0): 6 Tools + Chest + Notice Exclamation Badge ---
    # 0: tool_hoe
    diag_handle(0, 0, 3, 9)
    c.rect(7, 2, 5, 3, OUTLINE)
    c.rect(8, 3, 3, 1, STEEL_M)
    c.rect(5, 3, 3, 3, OUTLINE)
    c.rect(6, 4, 1, 2, STEEL_L)

    # 1: tool_watering_can
    ox = 16
    c.rect(ox + 5, 6, 7, 7, OUTLINE)
    c.rect(ox + 6, 7, 5, 5, (76, 148, 208, 255))
    c.hline(ox + 6, 7, 5, (142, 204, 244, 255))
    c.hline(ox + 7, 4, 4, OUTLINE)
    c.vline(ox + 11, 4, 3, OUTLINE)
    c.hline(ox + 7, 5, 3, STEEL_L)
    c.px(ox + 4, 8, OUTLINE)
    c.px(ox + 3, 7, OUTLINE)
    c.px(ox + 2, 6, (142, 204, 244, 255))
    c.px(ox + 4, 7, (76, 148, 208, 255))
    c.px(ox + 3, 6, STEEL_L)

    # 2: tool_scythe
    ox = 32
    diag_handle(ox, 0, 3, 9)
    c.hline(ox + 6, 2, 6, OUTLINE)
    c.hline(ox + 5, 3, 6, STEEL_L)
    c.hline(ox + 4, 4, 4, STEEL_M)
    c.px(ox + 4, 5, STEEL_D)

    # 3: tool_axe
    ox = 48
    diag_handle(ox, 0, 3, 9)
    c.rect(ox + 7, 2, 5, 5, OUTLINE)
    c.rect(ox + 8, 3, 3, 3, STEEL_M)
    c.vline(ox + 7, 3, 3, STEEL_L)
    c.px(ox + 11, 3, WOOD_LIGHT)

    # 4: tool_pickaxe
    ox = 64
    diag_handle(ox, 0, 3, 9)
    c.hline(ox + 5, 2, 7, OUTLINE)
    c.hline(ox + 6, 3, 5, STEEL_L)
    c.px(ox + 4, 3, STEEL_M)
    c.px(ox + 11, 4, STEEL_M)
    c.px(ox + 12, 5, STEEL_D)

    # 5: tool_rod
    ox = 80
    for i in range(10):
        c.px(ox + 3 + i, 13 - i, WOOD_DARK)
        c.px(ox + 3 + i, 12 - i, WOOD_LIGHT)
    c.vline(ox + 12, 4, 6, (230, 238, 245, 255))
    c.rect(ox + 11, 10, 3, 2, (224, 58, 62, 255))
    c.hline(ox + 11, 12, 3, (248, 244, 236, 255))

    # 6: ui_chest
    ox = 96
    c.rect(ox + 2, 4, 12, 9, OUTLINE)
    c.rect(ox + 3, 5, 10, 3, WOOD_HIGH)
    c.rect(ox + 3, 8, 10, 4, WOOD_MID)
    c.hline(ox + 3, 8, 10, STEEL_D)
    c.rect(ox + 7, 7, 2, 3, GOLD)

    # 7: ui_notice_badge ('!' exclamation mark)
    ox = 112
    c.ellipse(ox + 8, 8, 6.2, 6.2, OUTLINE)
    c.ellipse(ox + 8, 8, 5.0, 5.0, GOLD)
    c.ellipse(ox + 7, 6, 2.5, 2.0, GOLD_L)
    c.rect(ox + 7, 4, 2, 5, OUTLINE)
    c.rect(ox + 7, 10, 2, 2, OUTLINE)

    # --- Row 1 (y=16): 6 Seed Packets + Wood + Stone ---
    seed_themes = [
        ((118, 186, 72, 255), (245, 232, 185, 255), (85, 178, 62, 255)),   # seed_parsnip
        ((216, 56, 72, 255), (232, 62, 78, 255), (72, 172, 58, 255)),      # seed_strawberry
        ((86, 176, 76, 255), (126, 206, 92, 255), (56, 125, 52, 255)),     # seed_melon
        ((226, 122, 36, 255), (242, 146, 48, 255), (72, 156, 54, 255)),    # seed_pumpkin
        ((138, 78, 212, 255), (174, 114, 242, 255), (88, 174, 128, 255)),  # seed_moonberry
        ((56, 198, 214, 255), (98, 236, 244, 255), (238, 228, 182, 255)),  # seed_glowshroom
    ]
    for idx, (banner_c, emb_c, accent_c) in enumerate(seed_themes):
        ox, oy = idx * 16, 16
        c.rect(ox + 3, oy + 2, 10, 12, OUTLINE)
        c.rect(ox + 4, oy + 3, 8, 10, PARCHMENT)
        c.hline(ox + 4, oy + 12, 8, PARCHMENT_SHADE)
        c.rect(ox + 4, oy + 3, 8, 3, banner_c)
        c.hline(ox + 4, oy + 2, 8, OUTLINE)
        # Miniature crop emblem centered in packet
        c.rect(ox + 6, oy + 8, 4, 3, emb_c)
        c.hline(ox + 7, oy + 7, 2, accent_c)
        c.px(ox + 8, oy + 10, accent_c)

    # 6: res_wood
    ox, oy = 96, 16
    c.rect(ox + 2, oy + 6, 12, 4, OUTLINE)
    c.rect(ox + 3, oy + 7, 10, 2, WOOD_MID)
    c.rect(ox + 11, oy + 7, 2, 2, DIRT_LIGHT)
    c.rect(ox + 3, oy + 10, 11, 4, OUTLINE)
    c.rect(ox + 4, oy + 11, 9, 2, WOOD_LIGHT)
    c.rect(ox + 11, oy + 11, 2, 2, PARCHMENT_SHADE)
    c.rect(ox + 4, oy + 3, 9, 4, OUTLINE)
    c.rect(ox + 5, oy + 4, 7, 2, WOOD_MID)
    c.rect(ox + 10, oy + 4, 2, 2, DIRT_LIGHT)

    # 7: res_stone
    ox, oy = 112, 16
    c.ellipse(ox + 8, oy + 9, 5.8, 4.5, OUTLINE)
    c.ellipse(ox + 8, oy + 9, 4.8, 3.5, STEEL_D)
    c.ellipse(ox + 7, oy + 8, 3.6, 2.5, (158, 162, 170, 255))
    c.rect(ox + 5, oy + 6, 3, 2, (206, 210, 218, 255))

    # --- Row 2 (y=32) & (0, 48): 9 Fish ---
    def draw_fish(ox: int, oy: int, body_c: tuple, belly_c: tuple, fin_c: tuple,
                  whisker: bool = False, crown: bool = False) -> None:
        # Tail
        c.rect(ox + 1, oy + 6, 3, 5, OUTLINE)
        c.rect(ox + 2, oy + 7, 2, 3, fin_c)
        # Body
        c.ellipse(ox + 8, oy + 8, 5.4, 3.8, OUTLINE)
        c.ellipse(ox + 8, oy + 8, 4.4, 2.8, body_c)
        c.ellipse(ox + 8, oy + 9, 3.5, 1.5, belly_c)
        # Dorsal fin
        c.rect(ox + 6, oy + 4, 4, 2, fin_c)
        # Eye & gill
        c.px(ox + 11, oy + 7, OUTLINE)
        c.px(ox + 10, oy + 8, fin_c)
        if whisker:
            c.hline(ox + 12, oy + 9, 2, OUTLINE)
            c.px(ox + 13, oy + 10, OUTLINE)
        if crown:
            c.px(ox + 10, oy + 3, GOLD)
            c.px(ox + 12, oy + 3, GOLD)
            c.hline(ox + 10, oy + 4, 3, GOLD_L)

    fish_specs = [
        (0, 32, (226, 138, 52, 255), (246, 198, 114, 255), (184, 88, 32, 255), False, False),   # fish_carp
        (16, 32, (112, 122, 74, 255), (178, 182, 128, 255), (76, 84, 48, 255), True, False),     # fish_catfish
        (32, 32, (116, 152, 178, 255), (236, 148, 142, 255), (84, 112, 138, 255), False, False), # fish_salmon
        (48, 32, (124, 206, 232, 255), (222, 246, 255, 255), (72, 154, 196, 255), False, False), # fish_ice_perch
        (64, 32, (48, 86, 148, 255), (186, 208, 228, 255), (34, 58, 108, 255), False, False),    # fish_tuna
        (80, 32, (54, 178, 96, 255), (224, 228, 112, 255), (34, 124, 62, 255), False, True),     # fish_legend_spring
        (96, 32, (218, 58, 52, 255), (252, 186, 72, 255), (156, 32, 32, 255), False, True),      # fish_legend_summer
        (112, 32, (218, 142, 38, 255), (252, 222, 118, 255), (168, 82, 24, 255), False, True),   # fish_legend_fall
        (0, 48, (76, 178, 236, 255), (232, 250, 255, 255), (44, 124, 186, 255), False, True),    # fish_legend_winter
    ]
    for fx, fy, bc, bel, fc, wh, cr in fish_specs:
        draw_fish(fx, fy, bc, bel, fc, wh, cr)

    # --- Row 3 (y=48): 3 Metal Bars + 2 Magical Products ---
    def draw_ingot(ox: int, oy: int, dark: tuple, mid: tuple, hi: tuple) -> None:
        c.rect(ox + 3, oy + 6, 10, 6, OUTLINE)
        c.rect(ox + 4, oy + 5, 8, 2, OUTLINE)
        c.rect(ox + 4, oy + 7, 8, 4, dark)
        c.rect(ox + 5, oy + 6, 6, 3, mid)
        c.hline(ox + 5, oy + 6, 5, hi)

    draw_ingot(16, 48, (162, 76, 38, 255), (218, 118, 58, 255), (248, 174, 116, 255))   # bar_copper
    draw_ingot(32, 48, (108, 120, 138, 255), (184, 198, 214, 255), (236, 244, 252, 255)) # bar_iron
    draw_ingot(48, 48, GOLD_D, GOLD, GOLD_L)                                              # bar_gold

    # 4: prod_mana_dew
    ox, oy = 64, 48
    c.rect(ox + 6, oy + 2, 4, 3, WOOD_MID)
    c.ellipse(ox + 8, oy + 9, 4.5, 4.8, OUTLINE)
    c.ellipse(ox + 8, oy + 9, 3.5, 3.8, (64, 174, 246, 255))
    c.ellipse(ox + 7, oy + 8, 1.5, 1.8, (196, 244, 255, 255))

    # 5: prod_slime_jelly
    ox, oy = 80, 48
    c.rect(ox + 5, oy + 3, 6, 2, WOOD_HIGH)
    c.rect(ox + 4, oy + 5, 8, 9, OUTLINE)
    c.rect(ox + 5, oy + 6, 6, 7, (78, 206, 132, 255))
    c.rect(ox + 6, oy + 7, 2, 3, (176, 248, 198, 255))

    # --- Row 4 (y=64): 8 Remaining Foods ---
    # 0: food_fried_egg
    ox, oy = 0, 64
    c.ellipse(ox + 8, oy + 9, 6.2, 4.8, OUTLINE)
    c.ellipse(ox + 8, oy + 9, 5.2, 3.8, (248, 246, 240, 255))
    c.ellipse(ox + 8, oy + 8, 2.5, 2.2, (248, 186, 42, 255))
    c.px(ox + 7, oy + 7, GOLD_L)

    # 1: food_pumpkin_soup
    ox, oy = 16, 64
    c.ellipse(ox + 8, oy + 11, 6, 3.5, OUTLINE)
    c.ellipse(ox + 8, oy + 10, 5.4, 3.0, WOOD_MID)
    c.ellipse(ox + 8, oy + 8, 5, 2.5, (238, 132, 38, 255))
    c.hline(ox + 7, oy + 8, 3, GOLD_L)
    c.px(ox + 7, oy + 4, (244, 244, 240, 200))

    # 2: food_strawberry_jam
    ox, oy = 32, 64
    c.rect(ox + 4, oy + 5, 8, 9, OUTLINE)
    c.rect(ox + 5, oy + 6, 6, 7, (214, 48, 68, 255))
    c.rect(ox + 6, oy + 8, 4, 3, PARCHMENT)
    c.rect(ox + 4, oy + 3, 8, 3, (238, 118, 138, 255))
    c.px(ox + 6, oy + 7, (255, 164, 176, 255))

    # 3: food_cheese
    ox, oy = 48, 64
    c.rect(ox + 3, oy + 7, 10, 6, OUTLINE)
    c.rect(ox + 5, oy + 5, 7, 3, OUTLINE)
    c.rect(ox + 4, oy + 8, 8, 4, GOLD)
    c.rect(ox + 6, oy + 6, 5, 2, GOLD_L)
    c.px(ox + 6, oy + 10, GOLD_D)
    c.px(ox + 10, oy + 9, GOLD_D)

    # 4: food_mayo
    ox, oy = 64, 64
    c.rect(ox + 5, oy + 3, 6, 2, GOLD)
    c.rect(ox + 4, oy + 5, 8, 9, OUTLINE)
    c.rect(ox + 5, oy + 6, 6, 7, (248, 240, 192, 255))
    c.rect(ox + 6, oy + 8, 4, 3, (224, 178, 78, 255))

    # 5: food_mana_elixir
    ox, oy = 80, 64
    c.rect(ox + 6, oy + 2, 4, 3, WOOD_LIGHT)
    c.rect(ox + 4, oy + 6, 8, 8, OUTLINE)
    c.rect(ox + 5, oy + 7, 6, 6, (44, 116, 224, 255))
    c.rect(ox + 6, oy + 8, 2, 3, (158, 224, 255, 255))
    c.px(ox + 10, oy + 4, GOLD_L)

    # 6: food_moonberry_pie
    ox, oy = 96, 64
    c.ellipse(ox + 8, oy + 10, 6.2, 4.2, OUTLINE)
    c.ellipse(ox + 8, oy + 9, 5.4, 3.4, (218, 168, 78, 255))
    c.ellipse(ox + 8, oy + 8, 4.2, 2.4, (132, 68, 188, 255))
    c.hline(ox + 5, oy + 8, 6, (238, 192, 102, 255))
    c.vline(ox + 8, oy + 6, 4, (238, 192, 102, 255))

    # 7: food_slime_candy
    ox, oy = 112, 64
    c.rect(ox + 2, oy + 6, 3, 4, (98, 232, 162, 255))
    c.rect(ox + 11, oy + 6, 3, 4, (98, 232, 162, 255))
    c.ellipse(ox + 8, oy + 8, 4.2, 3.6, OUTLINE)
    c.ellipse(ox + 8, oy + 8, 3.2, 2.6, (62, 212, 148, 255))
    c.px(ox + 7, oy + 7, (220, 255, 240, 255))

    c.save("sprites/item_icons.png")


def gen_title_clouds() -> None:
    # Soft layered pixel-art clouds for TitleScreen diorama (TEXTURE_FILTER_NEAREST, 0 PointLight2D)
    cloud_hi = (255, 251, 240, 232)
    cloud_mid = (247, 238, 218, 224)
    cloud_shade = (224, 210, 188, 210)
    cloud_rim = (255, 253, 246, 245)

    specs = [
        ("sprites/title_cloud_1.png", 64, 24, [
            (20, 14, 13.0, 6.5), (34, 11, 14.0, 8.0), (47, 15, 11.0, 5.5), (32, 16, 24.0, 4.5)
        ]),
        ("sprites/title_cloud_2.png", 80, 28, [
            (22, 17, 14.0, 7.0), (39, 13, 17.0, 9.5), (56, 16, 15.0, 7.5), (40, 19, 31.0, 5.0)
        ]),
        ("sprites/title_cloud_3.png", 56, 20, [
            (18, 12, 11.0, 5.2), (30, 10, 12.0, 6.5), (41, 13, 9.5, 4.8), (28, 13, 20.0, 3.8)
        ]),
    ]
    for rel_path, w, h, puffs in specs:
        c = Canvas(w, h)
        # Base warm underside
        for cx, cy, rx, ry in puffs:
            c.ellipse(cx, cy + 1.4, rx, ry, cloud_shade)
        # Mid soft puff body
        for cx, cy, rx, ry in puffs:
            c.ellipse(cx, cy, rx - 0.6, ry - 0.6, cloud_mid)
        # Bright top highlight
        for cx, cy, rx, ry in puffs:
            c.ellipse(cx - 0.8, cy - 1.5, max(2.0, rx - 2.4), max(1.6, ry - 2.4), cloud_hi)
        # Crisp sunlit top pixels
        for cx, cy, rx, ry in puffs[:3]:
            c.ellipse(cx - 1.2, cy - ry * 0.45, max(1.5, rx * 0.45), max(1.2, ry * 0.30), cloud_rim)
        c.save(rel_path)


if __name__ == "__main__":
    gen_terrain()
    gen_crops_and_props()
    gen_characters()
    gen_landmarks()
    gen_particles_and_lights()
    gen_ui_9slice()
    gen_animals_and_decor()
    gen_icons_and_splash()
    gen_mine_and_kitchen()
    gen_item_icons()
    gen_title_clouds()
    print("Generated all cozy pixel-art & 9-slice UI assets successfully.")
