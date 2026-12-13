from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import arabic_reshaper
from bidi.algorithm import get_display
ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "images" / "hero" / "shiraz_hero.jpg"
FONT_BOLD = ROOT / "assets" / "fonts" / "Vazirmatn-Bold.ttf"
FONT_REG = ROOT / "assets" / "fonts" / "Vazirmatn-Regular.ttf"
OUT.parent.mkdir(parents=True, exist_ok=True)
W, H = 1200, 600
img = Image.new("RGB", (W, H), (8,127,140))
draw = ImageDraw.Draw(img)
# Sky gradient
for y in range(H):
    ratio = y / H
    r = int(251 - (251-8)*ratio*0.7)
    g = int(246 - (246-127)*ratio*0.5)
    b = int(238 - (238-140)*ratio*0.3)
    draw.line([(0,y),(W,y)], fill=(r,g,b))
# Garden foreground
draw.rectangle([0, 420, W, H], fill=(251,246,238))
# Cypress silhouettes
for x in [180, 320, 480, 650, 820, 980]:
    draw.polygon([(x, 420), (x-45, 420), (x-10, 280), (x, 180), (x+10, 280), (x+45, 420)], fill=(19, 60, 35))
    draw.ellipse([x-12, 260, x+12, 284], fill=(199,109,50))
# Tile pattern ground
for x in range(0, W, 40):
    draw.line([(x, 460), (x+20, 440), (x+40, 460)], fill=(8,127,140), width=1)
# Text
try:
    title_font = ImageFont.truetype(str(FONT_BOLD), 54)
    sub_font = ImageFont.truetype(str(FONT_REG), 26)
    small_font = ImageFont.truetype(str(FONT_REG), 18)
except:
    title_font = ImageFont.load_default()
    sub_font = ImageFont.load_default()
    small_font = ImageFont.load_default()
def shape(t): return get_display(arabic_reshaper.reshape(t))
# Semi-transparent card
card = Image.new("RGBA", (W, H), (0,0,0,0))
cdraw = ImageDraw.Draw(card)
cdraw.rounded_rectangle([40, 40, 640, 260], radius=24, fill=(255,255,255,230))
img = Image.alpha_composite(img.convert("RGBA"), card).convert("RGB")
draw = ImageDraw.Draw(img)
draw.text((340, 85), shape("شیراز‌یار"), font=title_font, fill=(109,58,125), anchor="mm")
draw.text((340, 135), shape("شیراز را به سبک خودت تجربه کن"), font=sub_font, fill=(28,25,23), anchor="mm")
draw.text((340, 175), shape("برنامه‌ریز فارسی آفلاین • ۳۴ مکان با تصویر"), font=small_font, fill=(120,113,108), anchor="mm")
# Badge
draw.rounded_rectangle([40, 480, 260, 520], radius=12, fill=(109,58,125))
draw.text((150, 500), shape("۳۴ مکان • آفلاین"), font=small_font, fill=(255,255,255), anchor="mm")
img.save(OUT, "JPEG", quality=88, optimize=True)
print(f"hero saved to {OUT} {W}x{H}")
