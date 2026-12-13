"""Feature graphic (1024x500) for the Myket listing.

Geometric only -- Persian khatam tiling, cypress silhouettes, the ShirazYar
mark. No photography, so there is no image licence to clear (see
docs/store-assets.md, "Use only commissioned, owned, public-domain, or
explicitly licensed photography").

Drawn at 3x and downsampled, which is what keeps the tile lattice and the
Persian text edges clean at final size.
"""
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, str(Path(__file__).parent / "lib"))
import brandkit as bk  # noqa: E402
import fatext  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
BRAND = ROOT / "app" / "assets" / "brand"
FONT_BOLD = str(ROOT / "app" / "assets" / "fonts" / "Vazirmatn-Bold.ttf")
FONT_REG = str(ROOT / "app" / "assets" / "fonts" / "Vazirmatn-Regular.ttf")
OUT = Path(__file__).parent / "graphics"

W, H = 1024, 500
S = 3  # supersample factor

GRAPE = bk.GRAPE
TURQUOISE = bk.TURQUOISE
TEAL_DEEP = bk.TEAL_DEEP
ORANGE = bk.ORANGE

lerp = bk.lerp


def background(size):
    """Diagonal grape -> teal wash, painted per-row then sheared by a mask."""
    w, h = size
    base = Image.new("RGB", (w, h))
    draw = ImageDraw.Draw(base)
    for y in range(h):
        draw.line([(0, y), (w, y)], fill=lerp(GRAPE, TEAL_DEEP, y / h))
    # Horizontal pass keeps the right side (where the lockup sits) darker and
    # calmer so white text holds contrast.
    overlay = Image.new("L", (w, h))
    odraw = ImageDraw.Draw(overlay)
    for x in range(w):
        odraw.line([(x, 0), (x, h)], fill=int(150 * (x / w) ** 1.4))
    tint = Image.new("RGB", (w, h), TURQUOISE)
    return Image.composite(tint, base, overlay).convert("RGBA")


def cypress(draw, cx, base_y, width, height, fill):
    """Cypress: slim pointed crown over a short trunk, as in the mark."""
    trunk_h = height * 0.10
    crown_h = height - trunk_h
    crown_base = base_y - trunk_h
    left, right = [], []
    steps = 90
    for i in range(steps + 1):
        t = i / steps  # 0 = apex, 1 = crown base
        # Narrow, slightly asymmetric taper so it reads as a tree, not a leaf.
        half = (width / 2) * (math.sin(math.pi * t * 0.5 + 0.06) ** 0.9)
        half *= 1 - 0.10 * (1 - t)
        y = crown_base - crown_h * (1 - t)
        left.append((cx - half, y))
        right.append((cx + half, y))
    draw.polygon(left + list(reversed(right)), fill=fill)
    tw = width * 0.13
    draw.rectangle([cx - tw / 2, crown_base - 2, cx + tw / 2, base_y], fill=fill)


def arch_points(cx, base_y, width, jamb_h, total_h):
    """Two-centred Persian pointed arch: straight jambs, arcs meeting at an apex.

    A single ogee curve collapses into a cone; the two-centred construction is
    what gives the Vakil/Nasir al-Mulk profile its shoulders.
    """
    a = width / 2.0
    h = total_h - jamb_h  # rise above the spring line
    spring_y = base_y - jamb_h
    apex_y = base_y - total_h
    d = (h * h - a * a) / (2 * a)  # centre offset; needs h > a to stay pointed
    r = a + d
    theta = math.atan2(-h, d)

    right_arc, left_arc = [], []
    steps = 70
    for i in range(steps + 1):
        ang = theta * (i / steps)
        right_arc.append((cx - d + r * math.cos(ang), spring_y + r * math.sin(ang)))
        left_arc.append((cx + d - r * math.cos(ang), spring_y + r * math.sin(ang)))

    return (
        [(cx + a, base_y), (cx + a, spring_y)]
        + right_arc
        + list(reversed(left_arc))
        + [(cx - a, spring_y), (cx - a, base_y)]
    ), apex_y


def build():
    size = (W * S, H * S)
    img = background(size)
    img.alpha_composite(bk.khatam(size, S, alpha=24))

    # --- Left: a cypress garden seen through a Persian arch --------------
    base_y, arch_cx = 452 * S, 286 * S
    outer, _ = arch_points(arch_cx, base_y, 300 * S, 142 * S, 372 * S)
    inner, _ = arch_points(arch_cx, base_y, 252 * S, 130 * S, 336 * S)

    # Lit panel inside the arch, so the trees read as silhouettes against it.
    panel = Image.new("RGBA", size, (0, 0, 0, 0))
    ImageDraw.Draw(panel).polygon(inner, fill=(255, 252, 245, 54))
    img.alpha_composite(panel)

    # Grove, masked to the arch opening.
    grove = Image.new("RGBA", size, (0, 0, 0, 0))
    gd = ImageDraw.Draw(grove)
    for cx, ch, cw, fill in (
        (196, 138, 28, (11, 96, 106, 225)),
        (240, 196, 34, (11, 84, 94, 240)),
        (286, 258, 42, (9, 68, 78, 255)),
        (332, 192, 34, (11, 84, 94, 240)),
        (376, 134, 28, (11, 96, 106, 225)),
    ):
        cypress(gd, cx * S, base_y, cw * S, ch * S, fill)
    mask = Image.new("L", size, 0)
    ImageDraw.Draw(mask).polygon(inner, fill=255)
    img.alpha_composite(Image.composite(grove, Image.new("RGBA", size, (0, 0, 0, 0)), mask))

    # Arch reveal: outer stroke plus a thin inner stroke.
    strokes = Image.new("RGBA", size, (0, 0, 0, 0))
    sd = ImageDraw.Draw(strokes)
    sd.line(outer + [outer[0]], fill=(255, 255, 255, 78), width=int(3.5 * S), joint="curve")
    sd.line(inner + [inner[0]], fill=(255, 255, 255, 40), width=int(1.8 * S), joint="curve")
    img.alpha_composite(strokes)

    # Orange-blossom scatter in the lit sky of the arch, masked the same way.
    blossom = Image.new("RGBA", size, (0, 0, 0, 0))
    bd = ImageDraw.Draw(blossom)
    for bx, by, br in ((232, 178, 7), (340, 158, 6), (286, 118, 8)):
        bd.ellipse([(bx - br) * S, (by - br) * S, (bx + br) * S, (by + br) * S],
                   fill=ORANGE + (255,))
    img.alpha_composite(Image.composite(blossom, Image.new("RGBA", size, (0, 0, 0, 0)), mask))

    # Ground.
    gl = Image.new("RGBA", size, (0, 0, 0, 0))
    ImageDraw.Draw(gl).rectangle(
        [110 * S, base_y, 462 * S, base_y + int(3.5 * S)], fill=(255, 255, 255, 92)
    )
    img.alpha_composite(gl)

    # --- Right: brand lockup (RTL), inside an 80 px safe margin ----------
    right_edge = (W - 80) * S
    mark_px = 118 * S
    mark = Image.open(BRAND / "logo-mark-transparent-512.png").convert("RGBA")
    mark = mark.resize((mark_px, mark_px), Image.LANCZOS)

    glow = Image.new("RGBA", size, (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse(
        [right_edge - mark_px - 30 * S, 60 * S, right_edge + 30 * S, 60 * S + mark_px + 60 * S],
        fill=(255, 255, 255, 30),
    )
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(16 * S)))
    img.alpha_composite(mark, (right_edge - mark_px, 66 * S))

    fatext.draw(img, (right_edge, 208 * S), "شیراز‌یار", FONT_BOLD, 88 * S,
                (255, 255, 255, 255), anchor="rt")
    fatext.draw(img, (right_edge, 322 * S), "راهنمای فارسی دیدنی‌های شیراز",
                FONT_REG, 33 * S, (238, 228, 246, 255), anchor="rt")
    fatext.draw(img, (right_edge, 370 * S), "و برنامه‌ریزی ساده سفر",
                FONT_REG, 33 * S, (238, 228, 246, 255), anchor="rt")

    ImageDraw.Draw(img).rounded_rectangle(
        [right_edge - 120 * S, 430 * S, right_edge, 435 * S],
        radius=3 * S, fill=ORANGE + (255,),
    )

    final = img.convert("RGB").resize((W, H), Image.LANCZOS)
    OUT.mkdir(parents=True, exist_ok=True)
    path = OUT / "feature-graphic-1024x500.png"
    final.save(path, "PNG", optimize=True)
    print(f"{path.name}  {final.size}  {path.stat().st_size // 1024} KB")
    return final


if __name__ == "__main__":
    build()
