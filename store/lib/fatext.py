"""Correct Persian/RTL text rendering: HarfBuzz shaping + FreeType rasterization.

The previous store generator used arabic_reshaper + python-bidi, which mangled
mixed Persian/Latin strings (e.g. «شیراز‌یار • ShirazYar» rendered as «رای‌زاری‌ش»).
HarfBuzz does real OpenType shaping, so ligatures, half-spaces (ZWNJ) and
Persian digits come out exactly as the app renders them.
"""
from functools import lru_cache

import freetype
import uharfbuzz as hb
from PIL import Image

# Arabic-script blocks, incl. ZWNJ (U+200C) and Persian digits (U+06F0-U+06F9).
_RTL_RANGES = (
    (0x0590, 0x05FF), (0x0600, 0x06FF), (0x0700, 0x074F), (0x0750, 0x077F),
    (0x08A0, 0x08FF), (0xFB50, 0xFDFF), (0xFE70, 0xFEFF), (0x200C, 0x200D),
)
# Characters that take direction from their neighbours.
_NEUTRAL = set(" \t\u00a0،؛|/\-–—•·:.،,()[]{}«»\"'")


# Arabic-Indic and Persian digits. Bidi treats digits as numbers rather than
# RTL letters, so they keep left-to-right order inside a Persian line: ۳۴ must
# not render as ۴۳, and ۰۹:۰۰ must not render as ۰۰:۹۰.
_DIGIT_RANGES = ((0x0030, 0x0039), (0x0660, 0x0669), (0x06F0, 0x06F9))


def _is_digit(ch):
    cp = ord(ch)
    return any(lo <= cp <= hi for lo, hi in _DIGIT_RANGES)


def _is_rtl(ch):
    if _is_digit(ch):
        return False
    cp = ord(ch)
    return any(lo <= cp <= hi for lo, hi in _RTL_RANGES)


@lru_cache(maxsize=None)
def _fonts(path, size_px):
    with open(path, "rb") as fh:
        data = fh.read()
    hb_font = hb.Font(hb.Face(hb.Blob(data)))
    hb_font.scale = (size_px * 64, size_px * 64)
    ft_face = freetype.Face(path)
    ft_face.set_char_size(size_px * 64)
    return hb_font, ft_face


def _segment(text, base_rtl):
    """Split text into (run_text, run_is_rtl) in logical order.

    Characters are classed RTL / LTR / neutral. A neutral stretch joins its
    neighbours when both sit on the same side, so shaping and kerning survive
    inside a word or phrase. On a direction boundary it becomes its own run at
    paragraph direction -- that is what keeps the bullet in «شیراز‌یار • ShirazYar»
    between the two names instead of drifting to the far edge.
    """
    classes = []
    for ch in text:
        if ch in _NEUTRAL:
            classes.append(None)
        else:
            classes.append(_is_rtl(ch))

    # Group consecutive characters of the same class.
    groups = []
    for ch, cls in zip(text, classes):
        if groups and groups[-1][1] == cls:
            groups[-1][0] += ch
        else:
            groups.append([ch, cls])

    # Resolve each neutral group from the runs on either side of it.
    for i, group in enumerate(groups):
        if group[1] is not None:
            continue
        before = next((g[1] for g in reversed(groups[:i]) if g[1] is not None), None)
        after = next((g[1] for g in groups[i + 1:] if g[1] is not None), None)
        if before is not None and before == after:
            group[1] = before
        elif before is None and after is not None:
            group[1] = after
        elif after is None and before is not None:
            group[1] = before
        else:
            group[1] = base_rtl

    # Merge neighbours that ended up with the same direction.
    runs = []
    for run_text, rtl in groups:
        if runs and runs[-1][1] == rtl:
            runs[-1][0] += run_text
        else:
            runs.append([run_text, rtl])
    return [(t, r) for t, r in runs]


def _shape(text, rtl, path, size_px):
    hb_font, ft_face = _fonts(path, size_px)
    buf = hb.Buffer()
    buf.add_str(text)
    buf.direction = "rtl" if rtl else "ltr"
    buf.script = "Arab" if rtl else "Latn"
    buf.language = "fa" if rtl else "en"
    hb.shape(hb_font, buf, {"kern": True, "liga": True})
    return buf.glyph_infos, buf.glyph_positions, ft_face


def measure(text, path, size_px, base_rtl=True):
    width = 0
    for run_text, run_rtl in _segment(text, base_rtl):
        _, positions, _ = _shape(run_text, run_rtl, path, size_px)
        width += sum(p.x_advance for p in positions) / 64.0
    return width


def draw(img, xy, text, path, size_px, fill, base_rtl=True, anchor="rt"):
    """Draw shaped text onto a PIL RGBA image.

    anchor: two chars, horizontal (l/m/r) + vertical (t/m/b), matching PIL's
    convention closely enough for layout work. Coordinates are the anchor point.
    """
    width = measure(text, path, size_px, base_rtl)
    _, ft_face = _fonts(path, size_px)
    ascender = ft_face.size.ascender / 64.0
    descender = ft_face.size.descender / 64.0
    line_h = ascender - descender

    x, y = xy
    if anchor[0] == "m":
        x -= width / 2.0
    elif anchor[0] == "r":
        x -= width
    if anchor[1] == "t":
        baseline = y + ascender
    elif anchor[1] == "m":
        baseline = y + ascender - line_h / 2.0
    else:
        baseline = y

    runs = _segment(text, base_rtl)
    if base_rtl:
        runs = list(reversed(runs))  # visual order for an RTL paragraph

    pen = x
    for run_text, run_rtl in runs:
        infos, positions, ft = _shape(run_text, run_rtl, path, size_px)
        for info, pos in zip(infos, positions):
            ft.load_glyph(info.codepoint, freetype.FT_LOAD_RENDER)
            bitmap = ft.glyph.bitmap
            if bitmap.width and bitmap.rows:
                glyph = Image.frombytes(
                    "L", (bitmap.width, bitmap.rows), bytes(bitmap.buffer)
                )
                gx = int(round(pen + pos.x_offset / 64.0 + ft.glyph.bitmap_left))
                gy = int(round(baseline - pos.y_offset / 64.0 - ft.glyph.bitmap_top))
                solid = Image.new("RGBA", glyph.size, fill)
                img.paste(solid, (gx, gy), glyph)
            pen += pos.x_advance / 64.0
    return width
