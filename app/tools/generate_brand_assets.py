import math
from pathlib import Path

import arabic_reshaper
from bidi.algorithm import get_display
from PIL import Image, ImageDraw, ImageFont


ROOT = Path(__file__).resolve().parents[1]
BRAND = ROOT / "assets" / "brand"
RES = ROOT / "android" / "app" / "src" / "main" / "res"
FONT_REGULAR = ROOT / "assets" / "fonts" / "Vazirmatn-Regular.ttf"
FONT_BOLD = ROOT / "assets" / "fonts" / "Vazirmatn-Bold.ttf"

GRAPE = "#6D3A7D"
TURQUOISE = "#087F8C"
ORANGE = "#C76D32"
WARM = "#FBF6EE"
INK = "#1C1917"


def draw_mark(canvas: Image.Image, box: tuple[int, int, int, int], background: bool) -> None:
    draw = ImageDraw.Draw(canvas)
    left, top, right, bottom = box
    width = right - left
    if background:
        draw.rectangle((left, top, right, bottom), fill=GRAPE)

    def point(x: float, y: float) -> tuple[int, int]:
        return (round(left + width * x), round(top + width * y))

    draw.polygon(
        [
            point(0.34, 0.14),
            point(0.66, 0.14),
            point(0.86, 0.34),
            point(0.86, 0.66),
            point(0.66, 0.86),
            point(0.34, 0.86),
            point(0.14, 0.66),
            point(0.14, 0.34),
        ],
        fill=TURQUOISE,
    )
    right_edge = []
    left_edge = []
    for index in range(33):
        progress = index / 32
        y = 0.22 + progress * 0.51
        half_width = (
            0.125 * math.sin(math.pi * progress * 0.88) ** 0.72
            * (1 - 0.22 * progress)
            + 0.025 * progress
        )
        right_edge.append(point(0.50 + half_width, y))
        left_edge.append(point(0.50 - half_width, y))
    draw.polygon(right_edge + list(reversed(left_edge)), fill=WARM)
    route_width = max(1, round(width * 0.05))
    draw.line(
        [point(0.49, 0.69), point(0.49, 0.57), point(0.42, 0.50)],
        fill=GRAPE,
        width=route_width,
        joint="curve",
    )
    draw.line(
        [point(0.49, 0.57), point(0.59, 0.44)],
        fill=GRAPE,
        width=route_width,
    )
    radius = width * 0.039
    center = point(0.59, 0.41)
    draw.ellipse(
        (center[0] - radius, center[1] - radius, center[0] + radius, center[1] + radius),
        fill=ORANGE,
    )


def render_icon(size: int) -> Image.Image:
    scale = 4
    image = Image.new("RGB", (size * scale, size * scale), GRAPE)
    draw_mark(image, (0, 0, size * scale, size * scale), background=True)
    return image.resize((size, size), Image.Resampling.LANCZOS)


def render_transparent_mark(size: int) -> Image.Image:
    scale = 4
    image = Image.new("RGBA", (size * scale, size * scale), (0, 0, 0, 0))
    draw_mark(image, (0, 0, size * scale, size * scale), background=False)
    return image.resize((size, size), Image.Resampling.LANCZOS)


def render_lockup() -> Image.Image:
    image = Image.new("RGB", (1200, 400), "white")
    mark = render_transparent_mark(300)
    image.paste(mark, (820, 50), mark)
    draw = ImageDraw.Draw(image)
    title = ImageFont.truetype(str(FONT_BOLD), 106)
    tagline = ImageFont.truetype(str(FONT_REGULAR), 34)
    draw.text(
        (760, 102),
        get_display(arabic_reshaper.reshape("شیراز‌یار")),
        font=title,
        fill=GRAPE,
        anchor="ra",
    )
    draw.text(
        (760, 220),
        get_display(arabic_reshaper.reshape("شیراز را به سبک خودت تجربه کن")),
        font=tagline,
        fill=INK,
        anchor="ra",
    )
    return image


def main() -> None:
    BRAND.mkdir(parents=True, exist_ok=True)
    render_icon(512).save(BRAND / "store-icon-512.png", optimize=True)
    render_transparent_mark(512).save(
        BRAND / "logo-mark-transparent-512.png", optimize=True
    )
    render_lockup().save(BRAND / "logo-primary-light-1200x400.png", optimize=True)

    densities = {
        "mdpi": 48,
        "hdpi": 72,
        "xhdpi": 96,
        "xxhdpi": 144,
        "xxxhdpi": 192,
    }
    for density, size in densities.items():
        destination = RES / f"mipmap-{density}"
        destination.mkdir(parents=True, exist_ok=True)
        icon = render_icon(size)
        icon.save(destination / "ic_launcher.png", optimize=True)
        icon.save(destination / "ic_launcher_round.png", optimize=True)


if __name__ == "__main__":
    main()
