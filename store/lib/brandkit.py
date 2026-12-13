"""Shared ShirazYar brand drawing helpers for store graphics."""
import math

from PIL import Image, ImageDraw, ImageFilter

GRAPE = (109, 58, 125)
GRAPE_DEEP = (72, 34, 84)
TURQUOISE = (8, 127, 140)
TEAL_DEEP = (9, 74, 84)
ORANGE = (199, 109, 50)
CREAM = (251, 246, 238)
INK = (28, 25, 23)


def lerp(a, b, t):
    return tuple(int(round(a[i] * (1 - t) + b[i] * t)) for i in range(3))


def gradient(size, top, bottom):
    w, h = size
    img = Image.new("RGB", (w, h))
    draw = ImageDraw.Draw(img)
    for y in range(h):
        draw.line([(0, y), (w, y)], fill=lerp(top, bottom, y / max(1, h - 1)))
    return img.convert("RGBA")


def khatam(size, scale, alpha=24, step=78):
    """Eight-point Persian star lattice, the classic Shirazi tile motif."""
    w, h = size
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    step = step * scale
    r = step * 0.46
    line = max(1, int(round(1.6 * scale)))
    for gy in range(-1, h // step + 2):
        for gx in range(-1, w // step + 2):
            cx, cy = gx * step + step / 2, gy * step + step / 2
            for rot in (0, math.pi / 4):
                pts = [
                    (cx + r * math.cos(rot + i * math.pi / 2),
                     cy + r * math.sin(rot + i * math.pi / 2))
                    for i in range(4)
                ]
                draw.polygon(pts, outline=(255, 255, 255, alpha), width=line)
    return layer


def rounded_mask(size, radius):
    mask = Image.new("L", size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, size[0] - 1, size[1] - 1],
                                           radius=radius, fill=255)
    return mask


def paste_screenshot(canvas, shot, box, radius, shadow=True):
    """Drop an unmodified device capture onto the canvas with rounded corners.

    The pixels inside stay exactly as captured -- only the corners are masked
    and a shadow is drawn behind, so the screen itself is never retouched.
    """
    x, y, w, h = box
    shot = shot.convert("RGBA").resize((w, h), Image.LANCZOS)
    mask = rounded_mask((w, h), radius)

    if shadow:
        pad = radius * 3
        layer = Image.new("RGBA", (w + pad * 2, h + pad * 2), (0, 0, 0, 0))
        ImageDraw.Draw(layer).rounded_rectangle(
            [pad, pad, pad + w, pad + h], radius=radius, fill=(0, 0, 0, 110)
        )
        layer = layer.filter(ImageFilter.GaussianBlur(radius * 0.75))
        canvas.alpha_composite(layer, (x - pad, y - pad + int(radius * 0.35)))

    canvas.paste(shot, (x, y), mask)
    # Hairline edge so light screenshots don't bleed into a light background.
    ImageDraw.Draw(canvas).rounded_rectangle(
        [x, y, x + w - 1, y + h - 1], radius=radius,
        outline=(255, 255, 255, 46), width=max(1, w // 360),
    )
