# Myket store assets

Everything here is generated from **real captures of the signed release build**.
The old hand-drawn mockups are quarantined in `_rejected/` — see that README.

```
store/
  capture.py               drive a real phone over adb
  make_screenshots.py      raw captures -> 1080x1920 store screenshots
  make_video.py            raw recording -> 1080x1920 promo
  make_feature_graphic.py  1024x500 feature graphic (no capture needed)
  lib/fatext.py            Persian text: HarfBuzz shaping + FreeType raster
  lib/brandkit.py          palette, gradient, khatam tiling, screenshot frame
  raw/                     untouched device captures (input)
  graphics/                deliverables (output)
```

## One-time setup

```bash
pip install pillow uharfbuzz freetype-py
```

`uharfbuzz` + `freetype-py` replace `arabic_reshaper` + `python-bidi`. The old
pair mangled mixed Persian/Latin — «شیراز‌یار • ShirazYar» came out as
«رای‌زاری‌ش» — and reversed Persian digits (۳۴ → ۴۳, ۰۹:۰۰ → ۰۰:۹۰).

## 1. Connect the phone

On the phone: Settings → About → tap *Build number* 7×, then Developer
options → **USB debugging** on. Connect USB, choose **File transfer**, accept
the RSA prompt.

```bash
cd store
python capture.py devices
```

## 2. Install the signed build

Screenshots must come from the exact APK submitted to Myket.

```bash
python capture.py install
python capture.py launch
```

## 3. Capture the shots

Turn on **airplane mode off / Wi-Fi on** before the map shot so tiles load, and
before capture set the phone to a clean state: full battery or hidden battery
percentage, no personal notifications, no debug banner. Walk through onboarding
once so the app has a real trip to show.

| # | Screen | Must be visible | `raw/` name |
|---|---|---|---|
| 1 | Home | real place cards, Persian RTL hierarchy | `home.png` |
| 2 | Discover | search field with a real Persian query, filter chips | `discover.png` |
| 3 | Discover + map | map toggle on, OSM tiles loaded, markers | `map.png` |
| 4 | Place detail | one verified place, «نیازمند بررسی پیش از مراجعه» notice | `place.png` |
| 5 | Plan | a real generated itinerary, ordered stops | `plan.png` |
| 6 | Premium | **the price string Myket returns at runtime** — never a typed number | `premium.png` |

```bash
python capture.py shot home
```

Shot 6 only counts once Myket billing is live in the console; until then, ship
the first five and add Premium later. A hardcoded price is the single most
likely rejection cause.

Then:

```bash
python make_screenshots.py
```

## 4. Record the video

```bash
python record_walkthrough.py 30
python make_video.py
```

`record_walkthrough.py` drives the app itself, on a timeline that matches
`CAPTIONS` in `make_video.py`. Change both together if you re-time it.

Use `capture.py record` only for a hand-driven take.

### Device gotchas found on the Galaxy A52s (SM-A528B, Android 14)

- **`screenrecord` size matters.** At the native `1080x2400` and at `864x1920`
  the encoder wrote a 1-frame file. `720x1600` (same 2.222 aspect) records
  normally. If you get a tiny file, try another size in `record_walkthrough.py`.
- **Drive input from the same process.** Sending `adb shell input` from a
  separate shell while `screenrecord` ran also produced 1–2 frame files. The
  threaded driver in `record_walkthrough.py` is what avoids this.
- **Swipes near cards navigate.** Start scroll swipes low (`y≈2000`) and travel
  far (≈700 px) or a card opens instead. Never swipe over the map — it pans the
  map, not the page. Toggle the map off and on to recentre it.
- **Persian cannot be typed over adb.** `adb shell input text` throws on
  non-ASCII. Latin transliteration ("eram" → باغ ارم) works and exercises the
  same search path.

### Before capturing

- Light theme: `adb shell cmd uimode night no`
- Clear the notification shade and turn on Do Not Disturb, so no personal
  notification icon lands in the status bar
- Restore both afterwards

## 5. Feature graphic

No device needed; geometric only, so there is no photo licence to clear.

```bash
python make_feature_graphic.py
```

## Before uploading

- [ ] Every screenshot is from the exact signed APK submitted to Myket
- [ ] Premium shot shows Myket's runtime price string
- [ ] No claim of an **offline map** anywhere — only place content is offline
- [ ] OSM attribution «© OpenStreetMap contributors» is visible on the map screen
- [ ] Record build version, device, capture date and SHA-256 of each submitted file
