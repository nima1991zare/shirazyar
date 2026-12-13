from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import arabic_reshaper
from bidi.algorithm import get_display

ROOT = Path(__file__).resolve().parents[1] / "app"
STORE = Path(__file__).resolve().parent
OUT = STORE / "screenshots"
OUT.mkdir(parents=True, exist_ok=True)

# Fonts
FONT_BOLD = ROOT / "assets" / "fonts" / "Vazirmatn-Bold.ttf"
FONT_REG = ROOT / "assets" / "fonts" / "Vazirmatn-Regular.ttf"
# Colors
GRAPE = (109, 58, 125)
TURQUOISE = (8, 127, 140)
ORANGE = (199, 109, 50)
WARM = (251, 246, 238)
INK = (28, 25, 23)
WHITE = (255, 255, 255)

def persian(text):
    return get_display(arabic_reshaper.reshape(text), base_dir='R')

def load_font(size, bold=False):
    try:
        return ImageFont.truetype(str(FONT_BOLD if bold else FONT_REG), size)
    except:
        return ImageFont.load_default()

# Backgrounds for 5 screens (alternating as per samples: saturated + light)
BACKGROUNDS = [
    (GRAPE, TURQUOISE),  # gradient grape->turquoise for home
    (TURQUOISE, (12, 90, 100)),  # turquoise deep
    ( (255,255,255), (232, 245, 233)),  # light warm like Snapp sample
    (ORANGE, (180, 70, 30)),  # warm orange
    ( (30, 30, 40), (60, 60, 70)),  # dark for premium like Namava sample
]

SCREENS = [
    {
        "title": "شیراز را به سبک خودت تجربه کن",
        "subtitle": "۳۴ مکان دیدنی با تصویر • آفلاین • چندروزه",
        "badge": "خانه • پیشنهاد ویژه",
        "bg": 0,
        "mock": "home"
    },
    {
        "title": "۳۴ مکان دیدنی را کشف کن",
        "subtitle": "جستجوی فارسی هوشمند • فیلتر دسته‌بندی",
        "badge": "کشف شیراز • باغ تا بازار",
        "bg": 1,
        "mock": "discover"
    },
    {
        "title": "برنامه چندروزه هوشمند",
        "subtitle": "روز ۱،۲،۳... • جابجایی، حذف، جایگزین",
        "badge": "برنامه سفر • تا ۷ روز",
        "bg": 2,
        "mock": "plan"
    },
    {
        "title": "نقشه آفلاین بدون VPN",
        "subtitle": "OpenStreetMap رایگان • فهرست همزمان",
        "badge": "نقشه • بدون فیلترشکن",
        "bg": 3,
        "mock": "map"
    },
    {
        "title": "پرمیوم یک‌بار، همیشه",
        "subtitle": "PDF، ذخیره نامحدود، مسیرهای موضوعی",
        "badge": "پرمیوم • ۹۹۰٬۰۰۰ ریال",
        "bg": 4,
        "mock": "premium"
    },
]

def draw_phone(draw, x, y, w, h, screen_type):
    # Phone frame
    r = 28
    # Shadow
    draw.rounded_rectangle([x-4, y-4, x+w+4, y+h+4], radius=r+4, fill=(0,0,0,30))
    # Body
    draw.rounded_rectangle([x, y, x+w, y+h], radius=r, fill=(20,20,20), outline=(60,60,70), width=2)
    # Screen
    draw.rounded_rectangle([x+8, y+12, x+w-8, y+h-12], radius=18, fill=WARM)
    # Notch
    draw.rounded_rectangle([x+w//2-45, y+12, x+w//2+45, y+28], radius=8, fill=(20,20,20))
    # Status bar
    draw.text((x+18, y+32), "9:54", font=load_font(11), fill=(60,60,60))
    draw.text((x+w-55, y+32), "◉ ۵۵%", font=load_font(9), fill=(60,60,60))
    # Nav bar inside screen
    draw.rounded_rectangle([x+12, y+48, x+w-12, y+78], radius=12, fill=WHITE, outline=(230,230,230))
    draw.text((x+18, y+58), persian("شیراز‌یار"), font=load_font(12, True), fill=GRAPE)
    # Content mock based on screen_type
    cy = y+90
    if screen_type == "home":
        # Hero card
        draw.rounded_rectangle([x+12, cy, x+w-12, cy+92], radius=14, fill=GRAPE)
        draw.text((x+w//2, cy+28), persian("شیراز را به سبک خودت"), font=load_font(11, True), fill=WHITE, anchor="mm")
        draw.text((x+w//2, cy+52), persian("۳۴ مکان با تصویر"), font=load_font(9), fill=(230,220,255), anchor="mm")
        draw.rounded_rectangle([x+w//2-40, cy+66, x+w//2+40, cy+82], radius=8, fill=WHITE)
        draw.text((x+w//2, cy+74), persian("ساخت برنامه"), font=load_font(8), fill=GRAPE, anchor="mm")
        cy += 104
        # 2 place cards
        for i in range(2):
            draw.rounded_rectangle([x+12, cy, x+w-12, cy+52], radius=12, fill=WHITE, outline=(230,230,230))
            draw.ellipse([x+18, cy+10, x+48, cy+40], fill=(200,220,230) if i==0 else (230,200,180))
            draw.text((x+58, cy+14), persian(["آرامگاه حافظ","باغ ارم"][i]), font=load_font(10, True), fill=INK)
            draw.text((x+58, cy+30), persian(["شعر و ادبیات","باغ‌های ایرانی"][i]), font=load_font(8), fill=(120,113,108))
            cy += 60
    elif screen_type == "discover":
        draw.rounded_rectangle([x+12, cy, x+w-12, cy+32], radius=10, fill=WHITE, outline=(200,220,230))
        draw.text((x+18, cy+10), persian("نام فارسی یا انگلیسی..."), font=load_font(8), fill=(150,150,150))
        cy += 42
        # filter chips
        for label in ["همه","باغ","تاریخ"]:
            draw.rounded_rectangle([x+12 + ["همه","باغ","تاریخ"].index(label)*58, cy, x+12 + ["همه","باغ","تاریخ"].index(label)*58+50, cy+22], radius=11, fill=TURQUOISE if label=="همه" else WHITE, outline=(200,220,230))
            draw.text((x+12 + ["همه","باغ","تاریخ"].index(label)*58+25, cy+11), persian(label), font=load_font(7), fill=WHITE if label=="همه" else INK, anchor="mm")
        cy += 30
        # map placeholder
        draw.rounded_rectangle([x+12, cy, x+w-12, cy+90], radius=12, fill=(200,235,240), outline=TURQUOISE)
        draw.ellipse([x+w//2-14, cy+35, x+w//2+14, cy+63], fill=GRAPE)
        draw.text((x+w//2, cy+72), "📍", font=load_font(12), fill=WHITE, anchor="mm")
        cy += 100
        # list
        draw.rounded_rectangle([x+12, cy, x+w-12, cy+52], radius=12, fill=WHITE, outline=(230,230,230))
        draw.text((x+18, cy+14), persian("مسجد نصیرالملک"), font=load_font(10, True), fill=INK)
        draw.text((x+18, cy+30), persian("تاریخ و معماری • مسجد صورتی"), font=load_font(8), fill=(120,113,108))
    elif screen_type == "plan":
        # Day header
        draw.rounded_rectangle([x+12, cy, x+w-12, cy+28], radius=8, fill=(230,245,240))
        draw.text((x+18, cy+8), persian("روز ۱  •  ۴ مقصد"), font=load_font(9, True), fill=TURQUOISE)
        cy += 36
        for i, name in enumerate(["حافظیه","باغ ارم","بازار وکیل"]):
            draw.rounded_rectangle([x+12, cy, x+w-12, cy+48], radius=12, fill=WHITE, outline=(230,230,230))
            draw.text((x+18, cy+8), persian(name), font=load_font(10, True), fill=INK)
            draw.text((x+18, cy+24), persian(f"۰۹:۰۰ تا ۱۰:۳۰ • {['نزدیک به قبلی','باغ ایرانی','خرید و بازار'][i]}"), font=load_font(7), fill=(120,113,108))
            # drag icon
            draw.text((x+w-28, cy+16), "≡", font=load_font(12), fill=(180,180,180))
            cy += 56
    elif screen_type == "map":
        draw.rounded_rectangle([x+12, cy, x+w-12, cy+110], radius=12, fill=(210,235,240), outline=TURQUOISE)
        # grid map lines
        for gx in [x+40, x+80, x+120]:
            draw.line([(gx, cy+10), (gx, cy+100)], fill=(180,210,220), width=1)
        for gy in [cy+30, cy+60, cy+90]:
            draw.line([(x+12, gy), (x+w-12, gy)], fill=(180,210,220), width=1)
        draw.ellipse([x+60-10, cy+40-10, x+60+10, cy+40+10], fill=GRAPE)
        draw.ellipse([x+110-10, cy+70-10, x+110+10, cy+70+10], fill=ORANGE)
        draw.text((x+w//2, cy+92), persian("بدون VPN • رایگان"), font=load_font(7), fill=TURQUOISE, anchor="mm")
        cy += 120
        draw.rounded_rectangle([x+12, cy, x+w-12, cy+52], radius=12, fill=WHITE, outline=(230,230,230))
        draw.text((x+18, cy+14), persian("حرم شاهچراغ"), font=load_font(10, True), fill=INK)
        draw.text((x+18, cy+30), persian("زیارتی و مذهبی • ۷۵ دقیقه"), font=load_font(8), fill=(120,113,108))
    elif screen_type == "premium":
        draw.rounded_rectangle([x+12, cy, x+w-12, cy+80], radius=14, fill=(109,58,125))
        draw.text((x+w//2, cy+18), "◆", font=load_font(16), fill=WHITE, anchor="mm")
        draw.text((x+w//2, cy+38), persian("پرمیوم"), font=load_font(12, True), fill=WHITE, anchor="mm")
        draw.text((x+w//2, cy+58), persian("۹۹۰٬۰۰۰ ریال • یک‌بار"), font=load_font(8), fill=(255,230,255), anchor="mm")
        cy += 90
        for feat in ["ذخیره نامحدود","خروجی PDF","مسیرهای موضوعی"]:
            draw.ellipse([x+18, cy+6, x+28, cy+16], fill=TURQUOISE)
            draw.text((x+34, cy+6), persian(feat), font=load_font(9), fill=INK)
            cy += 22

for idx, cfg in enumerate(SCREENS, 1):
    W, H = 1080, 1920
    bg1, bg2 = BACKGROUNDS[cfg["bg"]]
    # Create gradient background like samples
    img = Image.new("RGB", (W, H), bg1)
    draw = ImageDraw.Draw(img)
    # Gradient fill
    for y in range(H):
        t = y / H
        r = int(bg1[0]*(1-t) + bg2[0]*t)
        g = int(bg1[1]*(1-t) + bg2[1]*t)
        b = int(bg1[2]*(1-t) + bg2[2]*t)
        draw.line([(0,y),(W,y)], fill=(r,g,b))
    # Top icons like sample 1 (wifi etc) - subtle
    draw.text((W//2, 120), persian(cfg["badge"]), font=load_font(24), fill=(255,255,255,220), anchor="mm")
    draw.text((W//2, 170), persian(cfg["title"]), font=load_font(32, True), fill=WHITE, anchor="mm")
    draw.text((W//2, 215), persian(cfg["subtitle"]), font=load_font(20), fill=(255,255,255,200), anchor="mm")
    # Phone mockup centered
    phone_w, phone_h = 420, 860
    phone_x = (W - phone_w)//2
    phone_y = 280
    # Add outer glow like samples
    shadow = Image.new("RGBA", (W, H), (0,0,0,0))
    sdraw = ImageDraw.Draw(shadow)
    sdraw.rounded_rectangle([phone_x-10, phone_y-10, phone_x+phone_w+10, phone_y+phone_h+10], radius=36, fill=(0,0,0,30))
    img = Image.alpha_composite(img.convert("RGBA"), shadow).convert("RGB")
    draw = ImageDraw.Draw(img)
    draw_phone(draw, phone_x, phone_y, phone_w, phone_h, cfg["mock"])
    # Dots indicator like samples
    for i in range(5):
        cx = W//2 - 40 + i*20
        cy = phone_y + phone_h + 30
        r = 5 if i == idx-1 else 3
        col = WHITE if i == idx-1 else (255,255,255,120)
        draw.ellipse([cx-r, cy-r, cx+r, cy+r], fill=col)
    # Bottom Myket footer subtle
    draw.text((W//2, H-60), "شیراز‌یار • ShirazYar", font=load_font(18), fill=(255,255,255,180), anchor="mm")
    out = OUT / f"{idx:02d}_{cfg['mock']}.jpg"
    img.save(out, "JPEG", quality=92, optimize=True)
    print(f"saved {out.name} {out.stat().st_size//1024}KB")

print("All 5 done, check store/screenshots/")
