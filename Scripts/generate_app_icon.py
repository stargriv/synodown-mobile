from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter


ROOT = Path(__file__).resolve().parents[1]
ICONSET_DIR = ROOT / "SynoDownApp" / "Assets.xcassets" / "AppIcon.appiconset"

MASTER_SIZE = 1024
CORNER_RADIUS = 226
ACCENT = (40, 113, 180)

OUTPUTS = {
    "Icon-App-20x20@2x.png": 40,
    "Icon-App-20x20@3x.png": 60,
    "Icon-App-29x29@2x.png": 58,
    "Icon-App-29x29@3x.png": 87,
    "Icon-App-40x40@2x.png": 80,
    "Icon-App-40x40@3x.png": 120,
    "Icon-App-60x60@2x.png": 120,
    "Icon-App-60x60@3x.png": 180,
    "Icon-App-Store-1024x1024.png": 1024,
}


def lerp(start: float, end: float, amount: float) -> float:
    return start + (end - start) * amount


def blend(c1: tuple[int, int, int], c2: tuple[int, int, int], amount: float) -> tuple[int, int, int]:
    return tuple(int(lerp(a, b, amount)) for a, b in zip(c1, c2))


def rounded_mask(size: int, radius: int) -> Image.Image:
    mask = Image.new("L", (size, size), 0)
    draw = ImageDraw.Draw(mask)
    draw.rounded_rectangle((0, 0, size - 1, size - 1), radius=radius, fill=255)
    return mask


def build_background(size: int) -> Image.Image:
    top = (13, 36, 66)
    mid = ACCENT
    bottom = (9, 20, 37)
    image = Image.new("RGBA", (size, size))
    pixels = image.load()

    for y in range(size):
        for x in range(size):
            nx = x / (size - 1)
            ny = y / (size - 1)
            diagonal = max(0.0, min(1.0, (nx * 0.55 + ny * 0.95) / 1.35))
            if diagonal < 0.55:
                color = blend(top, mid, diagonal / 0.55)
            else:
                color = blend(mid, bottom, (diagonal - 0.55) / 0.45)

            glow = math.exp(-(((nx - 0.78) ** 2) / 0.02 + ((ny - 0.2) ** 2) / 0.04))
            glow_boost = int(55 * glow)
            pixels[x, y] = (
                min(255, color[0] + glow_boost),
                min(255, color[1] + glow_boost),
                min(255, color[2] + glow_boost),
                255,
            )

    return image


def add_atmosphere(base: Image.Image) -> None:
    size = base.size[0]

    grid = Image.new("RGBA", base.size, (0, 0, 0, 0))
    draw = ImageDraw.Draw(grid)
    stroke = int(size * 0.003)
    for x in range(int(size * 0.14), int(size * 0.88), int(size * 0.11)):
        draw.line((x, int(size * 0.12), x, int(size * 0.9)), fill=(255, 255, 255, 22), width=stroke)
    for y in range(int(size * 0.16), int(size * 0.86), int(size * 0.11)):
        draw.line((int(size * 0.12), y, int(size * 0.9), y), fill=(255, 255, 255, 16), width=stroke)
    base.alpha_composite(grid)

    halo = Image.new("RGBA", base.size, (0, 0, 0, 0))
    halo_draw = ImageDraw.Draw(halo)
    halo_draw.ellipse(
        (
            int(size * 0.2),
            int(size * 0.18),
            int(size * 0.84),
            int(size * 0.82),
        ),
        fill=(94, 214, 255, 30),
    )
    halo = halo.filter(ImageFilter.GaussianBlur(radius=size * 0.05))
    base.alpha_composite(halo)


def add_server_stack(base: Image.Image) -> None:
    size = base.size[0]
    layer = Image.new("RGBA", base.size, (0, 0, 0, 0))
    shadow = Image.new("RGBA", base.size, (0, 0, 0, 0))
    shadow_draw = ImageDraw.Draw(shadow)

    x0 = int(size * 0.22)
    x1 = int(size * 0.78)
    row_height = int(size * 0.135)
    gap = int(size * 0.036)
    top = int(size * 0.28)
    radius = int(size * 0.05)

    for index in range(3):
        y0 = top + index * (row_height + gap)
        y1 = y0 + row_height
        shadow_draw.rounded_rectangle(
            (x0 + int(size * 0.012), y0 + int(size * 0.018), x1 + int(size * 0.012), y1 + int(size * 0.018)),
            radius=radius,
            fill=(5, 15, 30, 90),
        )

    shadow = shadow.filter(ImageFilter.GaussianBlur(radius=size * 0.015))
    base.alpha_composite(shadow)

    draw = ImageDraw.Draw(layer)
    panel_fill = (242, 249, 255, 255)
    panel_edge = (204, 225, 242, 255)
    slot_fill = (23, 48, 78, 255)
    slot_glow = (80, 198, 235, 255)
    status_green = (92, 226, 165, 255)
    status_amber = (255, 195, 91, 255)

    for index in range(3):
        y0 = top + index * (row_height + gap)
        y1 = y0 + row_height
        draw.rounded_rectangle((x0, y0, x1, y1), radius=radius, fill=panel_fill, outline=panel_edge, width=int(size * 0.005))

        slot_left = int(lerp(x0, x1, 0.12))
        slot_right = int(lerp(x0, x1, 0.7))
        slot_top = y0 + int(row_height * 0.28)
        slot_bottom = y1 - int(row_height * 0.28)
        draw.rounded_rectangle(
            (slot_left, slot_top, slot_right, slot_bottom),
            radius=int(size * 0.018),
            fill=slot_fill,
        )

        for tick in range(5):
            line_x = int(lerp(slot_left + int(size * 0.018), slot_right - int(size * 0.018), tick / 4))
            draw.line(
                (line_x, slot_top + int(size * 0.012), line_x, slot_bottom - int(size * 0.012)),
                fill=(44, 96, 145, 150),
                width=max(1, int(size * 0.003)),
            )

        lamp_y = (y0 + y1) // 2
        lamp_radius = int(size * 0.015)
        lamp_x1 = int(lerp(x0, x1, 0.79))
        lamp_x2 = int(lerp(x0, x1, 0.88))
        lamp_color = status_green if index != 1 else status_amber
        draw.ellipse((lamp_x1 - lamp_radius, lamp_y - lamp_radius, lamp_x1 + lamp_radius, lamp_y + lamp_radius), fill=lamp_color)
        draw.ellipse((lamp_x2 - lamp_radius, lamp_y - lamp_radius, lamp_x2 + lamp_radius, lamp_y + lamp_radius), fill=slot_glow)

    base.alpha_composite(layer)


def add_control_mark(base: Image.Image) -> None:
    size = base.size[0]
    layer = Image.new("RGBA", base.size, (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)

    cx = size * 0.72
    cy = size * 0.28
    ring_r = size * 0.12

    draw.ellipse(
        (cx - ring_r, cy - ring_r, cx + ring_r, cy + ring_r),
        fill=(9, 30, 54, 220),
        outline=(126, 230, 255, 120),
        width=int(size * 0.008),
    )

    arrow = [
        (cx, cy + size * 0.07),
        (cx - size * 0.06, cy + size * 0.01),
        (cx - size * 0.02, cy + size * 0.01),
        (cx - size * 0.02, cy - size * 0.045),
        (cx + size * 0.02, cy - size * 0.045),
        (cx + size * 0.02, cy + size * 0.01),
        (cx + size * 0.06, cy + size * 0.01),
    ]
    draw.polygon(arrow, fill=(153, 238, 255, 255))
    draw.rounded_rectangle(
        (cx - size * 0.11, cy + size * 0.092, cx + size * 0.11, cy + size * 0.124),
        radius=size * 0.016,
        fill=(153, 238, 255, 255),
    )

    gloss = Image.new("RGBA", base.size, (0, 0, 0, 0))
    gloss_draw = ImageDraw.Draw(gloss)
    gloss_draw.ellipse(
        (cx - ring_r * 0.82, cy - ring_r * 0.88, cx + ring_r * 0.3, cy - ring_r * 0.08),
        fill=(255, 255, 255, 60),
    )
    gloss = gloss.filter(ImageFilter.GaussianBlur(radius=size * 0.02))

    base.alpha_composite(layer)
    base.alpha_composite(gloss)


def add_outer_finish(base: Image.Image) -> None:
    size = base.size[0]
    edge = Image.new("RGBA", base.size, (0, 0, 0, 0))
    draw = ImageDraw.Draw(edge)
    draw.rounded_rectangle(
        (3, 3, size - 4, size - 4),
        radius=CORNER_RADIUS,
        outline=(255, 255, 255, 55),
        width=max(2, int(size * 0.008)),
    )
    base.alpha_composite(edge)

    vignette = Image.new("L", base.size, 0)
    vignette_draw = ImageDraw.Draw(vignette)
    vignette_draw.ellipse(
        (int(size * -0.12), int(size * -0.06), int(size * 1.08), int(size * 1.16)),
        fill=255,
    )
    vignette = ImageChops.invert(vignette).filter(ImageFilter.GaussianBlur(radius=size * 0.06))
    shade = Image.new("RGBA", base.size, (0, 0, 0, 64))
    shade.putalpha(vignette)
    base.alpha_composite(shade)


def generate_master() -> Image.Image:
    base = build_background(MASTER_SIZE)
    add_atmosphere(base)
    add_server_stack(base)
    add_control_mark(base)
    add_outer_finish(base)

    mask = rounded_mask(MASTER_SIZE, CORNER_RADIUS)
    base.putalpha(mask)
    return base


def main() -> None:
    ICONSET_DIR.mkdir(parents=True, exist_ok=True)
    master = generate_master()

    for filename, size in OUTPUTS.items():
        image = master if size == MASTER_SIZE else master.resize((size, size), Image.Resampling.LANCZOS)
        image.save(ICONSET_DIR / filename)

    print(f"Generated {len(OUTPUTS)} app icon assets in {ICONSET_DIR}")


if __name__ == "__main__":
    main()