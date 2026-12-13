"""Compose Myket store screenshots (1080x1920) from real device captures.

Input:  store/raw/<name>.png  -- untouched `adb exec-out screencap` output.
Output: store/graphics/screenshots/NN_<name>.png

The captured screen is never retouched: it is scaled, corner-masked and placed.
Captions live outside the device frame, which is what docs/store-assets.md
requires ("preserve the genuine screen without retouching the app state").

Every caption below describes behaviour that exists in the signed build. In
particular there is no "offline map" claim -- map tiles stream from
tile.openstreetmap.org, so only the place content is offline.
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).parent / "lib"))
import brandkit as bk  # noqa: E402
import fatext  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
FONT_BOLD = str(ROOT / "app" / "assets" / "fonts" / "Vazirmatn-Bold.ttf")
FONT_REG = str(ROOT / "app" / "assets" / "fonts" / "Vazirmatn-Regular.ttf")
RAW = Path(__file__).parent / "raw"
OUT = Path(__file__).parent / "graphics" / "screenshots"

W, H = 1080, 1920
INSET = 72          # keep text inside this margin (store-assets.md)
CAPTION_TOP = 132
SHOT_TOP = 430

# (raw stem, headline, subline, gradient top, gradient bottom)
SHOTS = [
    ("home", "شیراز را به سبک خودت ببین",
     "۳۴ مکان دیدنی، آماده برای استفاده آفلاین",
     bk.GRAPE, (58, 44, 96)),
    ("discover", "همه دیدنی‌ها، دسته‌بندی‌شده",
     "با جست‌وجوی فارسی یا انگلیسی پیدا کن",
     (46, 60, 110), bk.TEAL_DEEP),
    ("map", "مکان‌ها را روی نقشه ببین",
     "نقشه OpenStreetMap، بدون نیاز به فیلترشکن",
     bk.TURQUOISE, (10, 70, 82)),
    ("place", "پیش از حرکت، جزئیات را بخوان",
     "توضیح، دسته‌بندی و یادآوری بررسی اطلاعات",
     (120, 74, 60), (78, 40, 62)),
    ("plan", "برنامه روزت را کنار هم بچین",
     "ترتیب بازدیدها را جابه‌جا، قفل یا حذف کن",
     (44, 96, 92), (18, 58, 74)),
    ("premium", "یک‌بار خرید، همیشه در دسترس",
     "خروجی PDF، ذخیره بیشتر و مسیرهای موضوعی",
     bk.GRAPE_DEEP, (40, 30, 58)),
]


def compose(stem, headline, subline, top, bottom, index):
    raw_path = RAW / f"{stem}.png"
    if not raw_path.exists():
        return None

    canvas = bk.gradient((W, H), top, bottom)
    canvas.alpha_composite(bk.khatam((W, H), 1, alpha=18, step=96))

    right = W - INSET
    fatext.draw(canvas, (right, CAPTION_TOP), headline, FONT_BOLD, 62,
                (255, 255, 255, 255), anchor="rt")
    fatext.draw(canvas, (right, CAPTION_TOP + 96), subline, FONT_REG, 36,
                (232, 224, 242, 255), anchor="rt")
    ImageDraw.Draw(canvas).rounded_rectangle(
        [right - 118, CAPTION_TOP + 178, right, CAPTION_TOP + 184],
        radius=3, fill=bk.ORANGE + (255,),
    )

    shot = Image.open(raw_path)
    shot_w = W - INSET * 2
    shot_h = int(round(shot.height * (shot_w / shot.width)))
    # Let a tall capture bleed off the bottom edge rather than shrink it.
    bk.paste_screenshot(canvas, shot, (INSET, SHOT_TOP, shot_w, shot_h), 40)

    OUT.mkdir(parents=True, exist_ok=True)
    out = OUT / f"{index:02d}_{stem}.png"
    canvas.convert("RGB").save(out, "PNG", optimize=True)
    return out


def main():
    made = 0
    for i, (stem, head, sub, top, bottom) in enumerate(SHOTS, 1):
        out = compose(stem, head, sub, top, bottom, i)
        if out:
            made += 1
            print(f"  {out.name}  {out.stat().st_size // 1024} KB")
        else:
            print(f"  [skip] store/raw/{stem}.png not captured yet")
    print(f"{made}/{len(SHOTS)} screenshots composed -> {OUT}")


if __name__ == "__main__":
    main()
