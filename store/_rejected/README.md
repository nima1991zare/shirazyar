# Do not upload these

Quarantined 2026-08-30. Kept only as a record of what was rejected and why.

`generate_store_assets.py` drew fake phone screens with PIL and saved them as
`01_home.jpg` … `05_premium.jpg`; `shirazyar_promo.mp4` is a slideshow of those
same drawings. None of it is a capture of the app.

## Why each file fails

| Problem | Where | Rule it breaks |
|---|---|---|
| Screens are illustrations, not captures — drawn rectangles, invented layout | all five JPEGs, the MP4 | `docs/store-assets.md`: "Do not use Figma-only screens, fabricated … or unimplemented features" |
| Fake status bar (hardcoded `9:54`, `۵۵%`) | all five | same doc: "no … fake status bars" |
| «نقشه آفلاین» — the map is not offline; tiles stream from `tile.openstreetmap.org` | `04_map.jpg`, MP4 | unsupported claim |
| Hardcoded «۹۹۰٬۰۰۰ ریال» | `05_premium.jpg`, MP4 | same doc: the Premium shot "must show the price string returned by Myket at runtime, never a manually composited or hardcoded `990,000 IRR` label" |
| Persian mangled — «شیراز‌یار» rendered as «رای‌زاری‌ش» | footer of every asset, MP4 | broken `arabic_reshaper` + `python-bidi` handling of mixed Persian/Latin |
| Roughly 60 % of each canvas is empty gradient | all five | unreadable at store thumbnail size |
| Washed-out, illegible caption text | MP4 | — |

## Replacement

Real captures plus a correct Persian text engine (HarfBuzz shaping, so
«شیراز‌یار» and Persian digits render as the app renders them):

- `store/capture.py` — installs the signed APK, screenshots and screen-records a real device
- `store/make_screenshots.py` — composes `store/raw/*.png` into Myket screenshots
- `store/make_video.py` — cuts the promo from `store/raw/walkthrough.mp4`
- `store/make_feature_graphic.py` — 1024×500 feature graphic

See `store/README.md`.
