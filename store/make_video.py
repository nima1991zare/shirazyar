"""Cut the Myket promo video from a real screen recording.

Input:  store/raw/walkthrough.mp4  -- `adb shell screenrecord` of the signed
        build, driven by hand on the phone.
Output: store/graphics/shirazyar-promo-1080x1920.mp4

Structure: brand intro card -> the real recording, letterboxed onto the brand
background with Persian captions -> outro card. The recording itself is only
scaled and padded; no frame is redrawn or faked.

Captions are pre-rendered to PNG with the HarfBuzz text engine and overlaid.
ffmpeg's drawtext has no Arabic shaping, so Persian typed there comes out
disconnected and reversed.
"""
import json
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).parent / "lib"))
import brandkit as bk  # noqa: E402
import fatext  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
FONT_BOLD = str(ROOT / "app" / "assets" / "fonts" / "Vazirmatn-Bold.ttf")
FONT_REG = str(ROOT / "app" / "assets" / "fonts" / "Vazirmatn-Regular.ttf")
BRAND = ROOT / "app" / "assets" / "brand"
RAW = Path(__file__).parent / "raw" / "walkthrough.mp4"
OUT = Path(__file__).parent / "graphics" / "shirazyar-promo-1080x1920.mp4"

W, H = 1080, 1920
FPS = 30
INTRO_S, OUTRO_S = 2.4, 2.6

# (start second, seconds shown, headline, subline) -- relative to the recording.
CAPTIONS = [
    (0.0, 5.0, "۳۴ مکان دیدنی شیراز", "آماده برای استفاده آفلاین"),
    (5.0, 6.0, "همه دیدنی‌ها روی نقشه", "نقشه OpenStreetMap، بدون فیلترشکن"),
    (11.0, 5.0, "دسته‌بندی و جست‌وجوی فارسی", "نام فارسی یا انگلیسی را بنویس"),
    (16.0, 12.0, "برنامه روزت را بچین", "جابه‌جا کن، قفل کن، حذف کن"),
]


def ffprobe(path):
    raw = subprocess.run(
        ["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries",
         "stream=width,height,duration", "-show_entries", "format=duration",
         "-of", "json", str(path)],
        check=True, stdout=subprocess.PIPE).stdout
    info = json.loads(raw)
    stream = info["streams"][0]
    duration = float(stream.get("duration") or info["format"]["duration"])
    return stream["width"], stream["height"], duration


def card(headline, subline, top, bottom, mark_px=250):
    img = bk.gradient((W, H), top, bottom)
    img.alpha_composite(bk.khatam((W, H), 1, alpha=20, step=96))
    mark = Image.open(BRAND / "logo-mark-transparent-512.png").convert("RGBA")
    mark = mark.resize((mark_px, mark_px), Image.LANCZOS)
    img.alpha_composite(mark, ((W - mark_px) // 2, 620))
    fatext.draw(img, (W // 2, 940), headline, FONT_BOLD, 84,
                (255, 255, 255, 255), anchor="mt")
    fatext.draw(img, (W // 2, 1064), subline, FONT_REG, 40,
                (232, 224, 242, 255), anchor="mt")
    ImageDraw.Draw(img).rounded_rectangle(
        [W // 2 - 70, 1160, W // 2 + 70, 1166], radius=3, fill=bk.ORANGE + (255,))
    return img.convert("RGB")


def caption_strip(headline, subline):
    """Transparent overlay: a caption band across the top of the frame."""
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    band = Image.new("RGBA", (W, 250), (0, 0, 0, 0))
    bd = ImageDraw.Draw(band)
    for y in range(250):
        bd.line([(0, y), (W, y)], fill=(18, 14, 28, int(215 * (1 - y / 250) ** 0.8)))
    img.alpha_composite(band, (0, 0))
    fatext.draw(img, (W - 64, 46), headline, FONT_BOLD, 56,
                (255, 255, 255, 255), anchor="rt")
    fatext.draw(img, (W - 64, 128), subline, FONT_REG, 34,
                (226, 216, 240, 255), anchor="rt")
    return img


def main():
    if not shutil.which("ffmpeg"):
        sys.exit("ffmpeg not found on PATH")
    if not RAW.exists():
        sys.exit(
            f"No recording at {RAW}.\n"
            "Record one first:  python capture.py record 25 walkthrough"
        )

    src_w, src_h, dur = ffprobe(RAW)
    print(f"recording: {src_w}x{src_h}  {dur:.1f}s")

    tmp = Path(tempfile.mkdtemp(prefix="shirazyar_video_"))
    try:
        intro = tmp / "intro.png"
        outro = tmp / "outro.png"
        card("شیراز‌یار", "راهنمای فارسی سفر شیراز",
             bk.GRAPE, (46, 30, 70)).save(intro)
        card("شیراز‌یار", "همین حالا از مایکت نصب کن",
             bk.TURQUOISE, (10, 62, 74)).save(outro)

        # Brand background behind the letterboxed recording.
        bg = tmp / "bg.png"
        b = bk.gradient((W, H), bk.GRAPE_DEEP, (18, 52, 64))
        b.alpha_composite(bk.khatam((W, H), 1, alpha=16, step=96))
        b.convert("RGB").save(bg)

        overlays, filters, inputs = [], [], []
        for i, (start, hold, head, sub) in enumerate(CAPTIONS):
            if start >= dur:
                continue
            path = tmp / f"cap{i}.png"
            caption_strip(head, sub).save(path)
            overlays.append((path, start, min(hold, dur - start)))

        # Input 0: background still. Input 1: the recording. Then captions.
        inputs += ["-loop", "1", "-t", f"{dur:.3f}", "-i", str(bg)]
        inputs += ["-i", str(RAW)]
        for path, _, _ in overlays:
            inputs += ["-i", str(path)]

        # Fit the phone capture inside the frame, leaving room for the caption.
        scale_h = H - 300
        chain = [
            f"[1:v]scale=-2:{scale_h}:flags=lanczos,format=rgba[shot]",
            "[0:v][shot]overlay=(W-w)/2:270:shortest=1[base]",
        ]
        label = "base"
        for i, (_, start, hold) in enumerate(overlays):
            nxt = f"ov{i}"
            chain.append(
                f"[{label}][{i + 2}:v]overlay=0:0:"
                f"enable='between(t,{start:.2f},{start + hold:.2f})'[{nxt}]"
            )
            label = nxt
        chain.append(f"[{label}]fade=t=in:st=0:d=0.4,"
                     f"fade=t=out:st={dur - 0.4:.2f}:d=0.4[body]")
        filters = ";".join(chain)

        body = tmp / "body.mp4"
        subprocess.run(
            ["ffmpeg", "-y", "-v", "error", *inputs,
             "-filter_complex", filters, "-map", "[body]",
             "-r", str(FPS), "-c:v", "libx264", "-preset", "slow",
             "-crf", "19", "-pix_fmt", "yuv420p", str(body)],
            check=True)

        # Intro / outro as their own clips, then concatenate.
        parts = []
        for name, still, secs in (("intro", intro, INTRO_S), ("outro", outro, OUTRO_S)):
            clip = tmp / f"{name}.mp4"
            subprocess.run(
                ["ffmpeg", "-y", "-v", "error", "-loop", "1", "-t", f"{secs}",
                 "-i", str(still), "-vf",
                 f"fade=t=in:st=0:d=0.5,fade=t=out:st={secs - 0.5:.2f}:d=0.5",
                 "-r", str(FPS), "-c:v", "libx264", "-preset", "slow",
                 "-crf", "19", "-pix_fmt", "yuv420p", str(clip)],
                check=True)
            parts.append(clip)

        listing = tmp / "concat.txt"
        listing.write_text(
            "".join(f"file '{p.as_posix()}'\n" for p in (parts[0], body, parts[1])),
            encoding="utf-8")

        OUT.parent.mkdir(parents=True, exist_ok=True)
        subprocess.run(
            ["ffmpeg", "-y", "-v", "error", "-f", "concat", "-safe", "0",
             "-i", str(listing), "-c:v", "libx264", "-preset", "slow",
             "-crf", "20", "-pix_fmt", "yuv420p", "-movflags", "+faststart",
             str(OUT)], check=True)

        w, h, total = ffprobe(OUT)
        print(f"{OUT.name}  {w}x{h}  {total:.1f}s  {OUT.stat().st_size // 1024} KB")
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


if __name__ == "__main__":
    main()
