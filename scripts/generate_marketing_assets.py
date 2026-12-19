#!/usr/bin/env python3
"""Deterministic CC0 marketing & ASO asset generator for Cozy Farm.

Uses Pillow with NEAREST resampling so all pixel-art sprites and bitmap
typography remain razor-sharp. Zero external font or network dependencies.
"""

from __future__ import annotations

from pathlib import Path
from PIL import Image, ImageDraw, features

ROOT = Path(__file__).resolve().parent.parent
SPRITES_DIR = ROOT / "assets" / "sprites"
ICONS_DIR = ROOT / "assets" / "icons"
OUT_DIR = ROOT / "site" / "assets"

# 5x7 crisp pixel-art bitmap font (uppercase + digits + basic punctuation)
FONT_5X7: dict[str, list[str]] = {
    "A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
    "B": ["11110", "10001", "10001", "11110", "10001", "10001", "11110"],
    "C": ["01110", "10001", "10000", "10000", "10000", "10001", "01110"],
    "D": ["11100", "10010", "10001", "10001", "10001", "10010", "11100"],
    "E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
    "F": ["11111", "10000", "10000", "11110", "10000", "10000", "10000"],
    "G": ["01110", "10001", "10000", "10111", "10001", "10001", "01110"],
    "H": ["10001", "10001", "10001", "11111", "10001", "10001", "10001"],
    "I": ["01110", "00100", "00100", "00100", "00100", "00100", "01110"],
    "J": ["00111", "00010", "00010", "00010", "10010", "10010", "01100"],
    "K": ["10001", "10010", "10100", "11000", "10100", "10010", "10001"],
    "L": ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
    "M": ["10001", "11011", "10101", "10101", "10001", "10001", "10001"],
    "N": ["10001", "11001", "10101", "10011", "10001", "10001", "10001"],
    "O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
    "P": ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
    "Q": ["01110", "10001", "10001", "10001", "10101", "10010", "01101"],
    "R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
    "S": ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
    "T": ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
    "U": ["10001", "10001", "10001", "10001", "10001", "10001", "01110"],
    "V": ["10001", "10001", "10001", "10001", "10001", "01010", "00100"],
    "W": ["10001", "10001", "10001", "10101", "10101", "11011", "10001"],
    "X": ["10001", "10001", "01010", "00100", "01010", "10001", "10001"],
    "Y": ["10001", "10001", "01010", "00100", "00100", "00100", "00100"],
    "Z": ["11111", "00001", "00010", "00100", "01000", "10000", "11111"],
    "0": ["01110", "10011", "10101", "10101", "11001", "10001", "01110"],
    "1": ["00100", "01100", "00100", "00100", "00100", "00100", "01110"],
    "2": ["01110", "10001", "00001", "00110", "01000", "10000", "11111"],
    "3": ["11110", "00001", "00001", "01110", "00001", "00001", "11110"],
    "4": ["00010", "00110", "01010", "10010", "11111", "00010", "00010"],
    "5": ["11111", "10000", "11110", "00001", "00001", "10001", "01110"],
    "6": ["01110", "10000", "10000", "11110", "10001", "10001", "01110"],
    "7": ["11111", "00001", "00010", "00100", "01000", "01000", "01000"],
    "8": ["01110", "10001", "10001", "01110", "10001", "10001", "01110"],
    "9": ["01110", "10001", "10001", "01111", "00001", "00001", "01110"],
    "-": ["00000", "00000", "00000", "11111", "00000", "00000", "00000"],
    "+": ["00000", "00100", "00100", "11111", "00100", "00100", "00000"],
    ".": ["00000", "00000", "00000", "00000", "00000", "01100", "01100"],
    "%": ["11001", "11010", "00100", "00100", "01011", "10011", "00000"],
    "•": ["00000", "00000", "01110", "01110", "01110", "00000", "00000"],
    " ": ["00000", "00000", "00000", "00000", "00000", "00000", "00000"],
}


def measure_pixel_text(text: str, scale: int, spacing: int = 1) -> tuple[int, int]:
    text = text.upper()
    if not text:
        return 0, 0
    cols = len(text) * 5 + (len(text) - 1) * spacing
    return cols * scale, 7 * scale


def draw_pixel_text(
    canvas: Image.Image,
    text: str,
    x: int,
    y: int,
    scale: int,
    fill: tuple[int, int, int, int],
    shadow: tuple[int, int, int, int] | None = (24, 34, 20, 255),
    outline: tuple[int, int, int, int] | None = None,
    spacing: int = 1,
) -> None:
    draw = ImageDraw.Draw(canvas)
    text = text.upper()

    def _plot(ox: int, oy: int, color: tuple[int, int, int, int]) -> None:
        cx = x + ox
        for ch in text:
            glyph = FONT_5X7.get(ch, FONT_5X7[" "])
            for row_i, row in enumerate(glyph):
                for col_i, bit in enumerate(row):
                    if bit == "1":
                        px = cx + col_i * scale
                        py = y + oy + row_i * scale
                        draw.rectangle([px, py, px + scale - 1, py + scale - 1], fill=color)
            cx += (5 + spacing) * scale

    if outline is not None:
        for dx in (-scale, 0, scale):
            for dy in (-scale, 0, scale):
                if dx != 0 or dy != 0:
                    _plot(dx, dy, outline)
    if shadow is not None:
        _plot(scale, scale, shadow)
    _plot(0, 0, fill)


def load_sprite(path: Path, box: tuple[int, int, int, int] | None = None, scale: int = 1) -> Image.Image:
    im = Image.open(path).convert("RGBA")
    if box is not None:
        im = im.crop(box)
    if scale != 1:
        im = im.resize((im.width * scale, im.height * scale), Image.Resampling.NEAREST)
    return im


def paste_rgba(dst: Image.Image, src: Image.Image, pos: tuple[int, int]) -> None:
    dst.alpha_composite(src, dest=pos)


def build_meadow_backdrop(width: int, height: int, horizon_y: int) -> Image.Image:
    canvas = Image.new("RGBA", (width, height), (124, 198, 232, 255))
    draw = ImageDraw.Draw(canvas)

    # Pixel-stepped sky gradient
    sky_bands = [
        (0.00, (96, 174, 219, 255)),
        (0.35, (124, 198, 232, 255)),
        (0.70, (166, 224, 240, 255)),
        (0.88, (208, 240, 224, 255)),
    ]
    for i, (frac, col) in enumerate(sky_bands):
        y0 = int(horizon_y * frac)
        y1 = int(horizon_y * (sky_bands[i + 1][0] if i + 1 < len(sky_bands) else 1.0))
        draw.rectangle([0, y0, width, y1], fill=col)

    # Distant rolling pixel hills
    hill_col_far = (74, 138, 62, 255)
    hill_col_mid = (84, 154, 64, 255)
    for x in range(0, width, 16):
        h1 = 18 + ((x * 3) % 24)
        draw.rectangle([x, horizon_y - h1, x + 15, horizon_y], fill=hill_col_far)
        h2 = 8 + ((x * 5 + 7) % 16)
        draw.rectangle([x, horizon_y - h2, x + 15, horizon_y], fill=hill_col_mid)

    # Crisp pixel clouds
    cloud_col = (248, 252, 255, 255)
    cloud_shadow = (218, 236, 244, 255)
    for cx, cy, cw in [(96, 48, 96), (420, 34, 128), (width - 210, 56, 112)]:
        draw.rectangle([cx + 12, cy, cx + cw - 12, cy + 16], fill=cloud_col)
        draw.rectangle([cx, cy + 8, cx + cw, cy + 24], fill=cloud_col)
        draw.rectangle([cx + 4, cy + 20, cx + cw - 4, cy + 24], fill=cloud_shadow)

    # Tiled grass ground from terrain_tileset.png
    terrain = Image.open(SPRITES_DIR / "terrain_tileset.png").convert("RGBA")
    grass_tile = terrain.crop((0, 0, 16, 16)).resize((48, 48), Image.Resampling.NEAREST)
    for gy in range(horizon_y, height, 48):
        for gx in range(0, width, 48):
            paste_rgba(canvas, grass_tile, (gx, gy))

    # Tilled soil farm plot on lower-left / center-left
    soil_tile = terrain.crop((16, 16, 32, 32)).resize((48, 48), Image.Resampling.NEAREST)
    plot_x0 = 48
    plot_y0 = horizon_y + 48
    for row in range(3):
        for col in range(5):
            paste_rgba(canvas, soil_tile, (plot_x0 + col * 48, plot_y0 + row * 48))

    return canvas


def populate_farm_scene(canvas: Image.Image, horizon_y: int) -> None:
    crops_sheet = SPRITES_DIR / "crops_and_props.png"
    animals_sheet = SPRITES_DIR / "animals_and_decor.png"

    # Landmarks
    house = load_sprite(SPRITES_DIR / "landmark_house.png", scale=4)
    tree = load_sprite(SPRITES_DIR / "tree.png", scale=4)
    coop = load_sprite(SPRITES_DIR / "landmark_coop.png", scale=3)

    paste_rgba(canvas, tree, (24, horizon_y - 104))
    paste_rgba(canvas, house, (148, horizon_y - 136))
    paste_rgba(canvas, tree, (canvas.width - 160, horizon_y - 96))
    paste_rgba(canvas, coop, (canvas.width - 292, horizon_y - 72))

    # Crops + Sprinkler Lv2 in tilled plot
    plot_x0 = 48
    plot_y0 = horizon_y + 48
    crop_boxes = [
        (48, 0, 64, 16),   # parsnip
        (48, 16, 64, 32),  # strawberry
        (48, 32, 64, 48),  # melon
        (48, 48, 64, 64),  # pumpkin
        (48, 64, 64, 80),  # moonberry
    ]
    for col in range(5):
        for row in range(3):
            if row == 1 and col == 2:
                sprinkler = load_sprite(crops_sheet, (112, 96, 128, 112), scale=3)
                paste_rgba(canvas, sprinkler, (plot_x0 + col * 48, plot_y0 + row * 48))
            else:
                box = crop_boxes[(col + row) % len(crop_boxes)]
                crop = load_sprite(crops_sheet, box, scale=3)
                paste_rgba(canvas, crop, (plot_x0 + col * 48, plot_y0 + row * 48))

    # Artisan machines + Ancient Tree trophy
    jar = load_sprite(crops_sheet, (80, 96, 96, 112), scale=4)
    press = load_sprite(crops_sheet, (96, 96, 112, 112), scale=4)
    trophy = load_sprite(crops_sheet, (112, 112, 128, 128), scale=4)
    paste_rgba(canvas, jar, (plot_x0 + 5 * 48 + 24, plot_y0 + 16))
    paste_rgba(canvas, press, (plot_x0 + 5 * 48 + 96, plot_y0 + 16))
    paste_rgba(canvas, trophy, (plot_x0 + 5 * 48 + 168, plot_y0 + 12))

    # Animals: Spirit Fox, Cow, Chicken + Heart
    fox = load_sprite(animals_sheet, (0, 64, 16, 80), scale=4)
    cow = load_sprite(animals_sheet, (48, 0, 64, 16), scale=4)
    chicken = load_sprite(animals_sheet, (0, 0, 16, 16), scale=4)
    heart = load_sprite(animals_sheet, (96, 0, 112, 16), scale=3)

    fox_x = canvas.width - 210
    fox_y = horizon_y + 72
    paste_rgba(canvas, fox, (fox_x, fox_y))
    paste_rgba(canvas, heart, (fox_x + 12, fox_y - 44))
    paste_rgba(canvas, cow, (canvas.width - 120, horizon_y + 42))
    paste_rgba(canvas, chicken, (canvas.width - 300, horizon_y + 92))


def generate_icon_and_favicon() -> None:
    bg = Image.open(ICONS_DIR / "icon_adaptive_bg_432.png").convert("RGBA")
    fg = Image.open(ICONS_DIR / "icon_adaptive_fg_432.png").convert("RGBA")
    composed = bg.copy()
    composed.alpha_composite(fg)

    icon_512 = composed.resize((512, 512), Image.Resampling.NEAREST)
    icon_512.save(OUT_DIR / "icon-512.png", format="PNG", optimize=True)
    if features.check("webp"):
        icon_512.save(OUT_DIR / "icon-512.webp", format="WEBP", lossless=True, method=6)

    favicon_32 = composed.resize((32, 32), Image.Resampling.NEAREST)
    favicon_32.save(OUT_DIR / "favicon-32.png", format="PNG", optimize=True)


def generate_feature_graphic() -> None:
    w, h = 1024, 500
    horizon_y = 250
    canvas = build_meadow_backdrop(w, h, horizon_y)
    populate_farm_scene(canvas, horizon_y)

    # Top title banner
    title = "COZY FARM"
    tw, _ = measure_pixel_text(title, scale=8, spacing=1)
    tx = (w - tw) // 2 + 40
    draw_pixel_text(
        canvas,
        title,
        tx,
        42,
        scale=8,
        fill=(255, 245, 200, 255),
        shadow=(38, 28, 18, 255),
        outline=(44, 66, 34, 255),
    )

    subtitle = "4-SEASON PIXEL FARMING RPG"
    sw, _ = measure_pixel_text(subtitle, scale=3, spacing=1)
    sx = (w - sw) // 2 + 40
    draw_pixel_text(
        canvas,
        subtitle,
        sx,
        118,
        scale=3,
        fill=(255, 255, 255, 255),
        shadow=(26, 44, 24, 255),
        outline=(36, 56, 32, 255),
    )

    rgb = canvas.convert("RGB")
    rgb.save(OUT_DIR / "feature-graphic-1024x500.png", format="PNG", optimize=True)
    if features.check("webp"):
        rgb.save(OUT_DIR / "feature-graphic-1024x500.webp", format="WEBP", lossless=True, method=6)


def generate_og_cover() -> None:
    w, h = 1200, 630
    horizon_y = 320
    canvas = build_meadow_backdrop(w, h, horizon_y)
    populate_farm_scene(canvas, horizon_y)

    title = "COZY FARM"
    tw, _ = measure_pixel_text(title, scale=9, spacing=1)
    tx = (w - tw) // 2 + 30
    draw_pixel_text(
        canvas,
        title,
        tx,
        54,
        scale=9,
        fill=(255, 245, 200, 255),
        shadow=(38, 28, 18, 255),
        outline=(44, 66, 34, 255),
    )

    subtitle = "100% OFFLINE • ZERO ADS • ANDROID"
    sw, _ = measure_pixel_text(subtitle, scale=3, spacing=1)
    sx = (w - sw) // 2 + 30
    draw_pixel_text(
        canvas,
        subtitle,
        sx,
        142,
        scale=3,
        fill=(255, 255, 255, 255),
        shadow=(26, 44, 24, 255),
        outline=(36, 56, 32, 255),
    )

    rgb = canvas.convert("RGB")
    rgb.save(OUT_DIR / "og-cover-1200x630.png", format="PNG", optimize=True)
    if features.check("webp"):
        rgb.save(OUT_DIR / "og-cover-1200x630.webp", format="WEBP", lossless=True, method=6)


def main() -> int:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    generate_icon_and_favicon()
    generate_feature_graphic()
    generate_og_cover()

    expected = {
        "icon-512.png": (512, 512),
        "feature-graphic-1024x500.png": (1024, 500),
        "og-cover-1200x630.png": (1200, 630),
        "favicon-32.png": (32, 32),
    }
    for name, dims in expected.items():
        p = OUT_DIR / name
        im = Image.open(p)
        assert im.size == dims, f"{name}: expected {dims}, got {im.size}"
        print(f"OK {name}: {im.size[0]}x{im.size[1]} ({p.stat().st_size} bytes)")

    for webp_name in ("icon-512.webp", "feature-graphic-1024x500.webp", "og-cover-1200x630.webp"):
        wp = OUT_DIR / webp_name
        if wp.exists():
            im = Image.open(wp)
            print(f"OK {webp_name}: {im.size[0]}x{im.size[1]} ({wp.stat().st_size} bytes)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
