from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import arabic_reshaper
from bidi.algorithm import get_display

ROOT = Path(__file__).resolve().parents[1]
PLACES_DIR = ROOT / "assets" / "images" / "places"
FONT_BOLD = ROOT / "assets" / "fonts" / "Vazirmatn-Bold.ttf"
FONT_REG = ROOT / "assets" / "fonts" / "Vazirmatn-Regular.ttf"

# Category colors
CATEGORY_COLOR = {
    "باغ‌های ایرانی": (8, 127, 140),
    "شعر و ادبیات": (109, 58, 125),
    "تاریخ و معماری": (199, 109, 50),
    "خرید و بازار": (180, 83, 42),
    "موزه‌ها": (63, 81, 90),
    "زیارتی و مذهبی": (0, 105, 120),
    "طبیعت و اطراف شیراز": (56, 120, 70),
    "سفرهای اطراف شیراز": (90, 90, 90),
}
DEFAULT_COLOR = (109, 58, 125)

PLACES = [
    ("hafez", "آرامگاه حافظ", "شعر و ادبیات"),
    ("saadi", "آرامگاه سعدی", "شعر و ادبیات"),
    ("eram", "باغ ارم", "باغ‌های ایرانی"),
    ("nasir-ol-molk", "مسجد نصیرالملک", "تاریخ و معماری"),
    ("vakil-bazaar", "بازار وکیل", "خرید و بازار"),
    ("vakil-mosque", "مسجد وکیل", "تاریخ و معماری"),
    ("vakil-bath", "حمام وکیل", "موزه‌ها"),
    ("karim-khan-citadel", "ارگ کریم‌خان", "تاریخ و معماری"),
    ("shah-cheragh", "حرم شاهچراغ", "زیارتی و مذهبی"),
    ("qavam-house", "خانه قوام", "تاریخ و معماری"),
    ("afif-abad", "باغ عفیف‌آباد", "باغ‌های ایرانی"),
    ("persepolis", "تخت جمشید", "سفرهای اطراف شیراز"),
    ("naqsh-e-rostam", "نقش رستم", "سفرهای اطراف شیراز"),
    ("pasargadae", "پاسارگاد", "سفرهای اطراف شیراز"),
    ("delgosha-garden", "باغ دلگشا", "باغ‌های ایرانی"),
    ("jahan-nama-garden", "باغ جهان‌نما", "باغ‌های ایرانی"),
    ("parsmuseum", "باغ نظر", "موزه‌ها"),
    ("khwaju-kermani", "خواجوی کرمانی", "شعر و ادبیات"),
    ("quran-gate", "دروازه قرآن", "تاریخ و معماری"),
    ("zeynat-ol-molk", "خانه زینت‌الملک", "تاریخ و معماری"),
    ("khan-school", "مدرسه خان", "تاریخ و معماری"),
    ("atigh-mosque", "مسجد عتیق", "زیارتی و مذهبی"),
    ("shapouri-house", "عمارت شاپوری", "تاریخ و معماری"),
    ("haft-tanan", "هفت‌تنان", "موزه‌ها"),
    ("vakil-water-reservoir", "آب‌انبار وکیل", "موزه‌ها"),
    ("moshir-caravanserai", "سرای مشیر", "خرید و بازار"),
    ("babakoohi", "باباکوهی", "طبیعت و اطراف شیراز"),
    ("drak-park", "پارک دراک", "طبیعت و اطراف شیراز"),
    ("music-museum", "موزه موسیقی", "موزه‌ها"),
    ("ilkhani-garden", "باغ ایلخانی", "باغ‌های ایرانی"),
    ("jannat-garden", "باغ جنت", "باغ‌های ایرانی"),
    ("qalat-village", "روستای قلات", "سفرهای اطراف شیراز"),
    ("maharloo-lake", "دریاچه مهارلو", "طبیعت و اطراف شیراز"),
    ("narenjestan-ghavam", "نارنجستان", "باغ‌های ایرانی"),
]

def shape(text):
    return get_display(arabic_reshaper.reshape(text))

PLACES_DIR.mkdir(parents=True, exist_ok=True)

for pid, name, cat in PLACES:
    color = CATEGORY_COLOR.get(cat, DEFAULT_COLOR)
    # Create 600x400 with rounded corners effect
    img = Image.new("RGB", (600, 400), (251, 246, 238))
    draw = ImageDraw.Draw(img)
    # Top gradient header
    for y in range(140):
        alpha = y / 140
        r = int(color[0] + (251 - color[0]) * (1 - alpha) * 0.3)
        g = int(color[1] + (246 - color[1]) * (1 - alpha) * 0.3)
        b = int(color[2] + (238 - color[2]) * (1 - alpha) * 0.3)
        draw.line([(0, y), (600, y)], fill=(r, g, b))
    # Decorative octagon like logo
    draw.ellipse([220, 35, 380, 195], fill=color, outline=(255,255,255), width=3)
    # Simple cypress inside
    draw.polygon([(300, 45), (285, 95), (295, 95), (275, 135), (285, 135), (260, 185), (340, 185), (315, 135), (325, 135), (305, 95), (315, 95)], fill=(251,246,238))
    draw.ellipse([290, 105, 310, 125], fill=(199,109,50))
    # Category tag
    cat_img = Image.new("RGBA", (600, 400), (0,0,0,0))
    cat_draw = ImageDraw.Draw(cat_img)
    try:
        cat_font = ImageFont.truetype(str(FONT_REG), 22)
        title_font = ImageFont.truetype(str(FONT_BOLD), 38)
        small_font = ImageFont.truetype(str(FONT_REG), 20)
    except:
        cat_font = ImageFont.load_default()
        title_font = ImageFont.load_default()
        small_font = ImageFont.load_default()
    cat_text = shape(cat)
    tw = cat_draw.textlength(cat_text, font=cat_font)
    cat_draw.rounded_rectangle([300 - tw/2 - 14, 200 - 14, 300 + tw/2 + 14, 200 + 14], radius=12, fill=color)
    cat_draw.text((300, 200), cat_text, font=cat_font, fill=(255,255,255), anchor="mm")
    # Name
    name_shaped = shape(name)
    # Wrap if too long
    try:
        nw = cat_draw.textlength(name_shaped, font=title_font)
        if nw > 540:
            # reduce font
            title_font = ImageFont.truetype(str(FONT_BOLD), 32)
    except:
        pass
    cat_draw.text((300, 260), name_shaped, font=title_font, fill=(28,25,23), anchor="mm")
    cat_draw.text((300, 305), shape("شیراز"), font=small_font, fill=(120,113,108), anchor="mm")
    img = Image.alpha_composite(img.convert("RGBA"), cat_img).convert("RGB")
    # Add subtle watermark
    draw2 = ImageDraw.Draw(img)
    draw2.text((12, 380), "ShirazYar • تصوير تزييني", font=small_font, fill=(180,170,160))
    out = PLACES_DIR / f"{pid}.jpg"
    img.save(out, "JPEG", quality=88, optimize=True)
    print(f"generated {pid}.jpg")

print(f"done {len(PLACES)} images to {PLACES_DIR}")
