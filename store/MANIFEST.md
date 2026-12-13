# Submitted asset manifest

Captured 2026-08-30 from a production-signed build on a real device.

## Source build

- APK: `app/build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`
- APK SHA-256: `DA48C1F551FD615B12B42FD4CAE5E078D772ED0D73ABB674AD059285B94CE69B`
- Size: 29,314,936 bytes
- versionName 9.0.0, versionCode 2009, minSdk 24, targetSdk 36
- Signing cert: `CN=ShirazYar, OU=Mobile, O=Nima, L=Shiraz, ST=Fars, C=IR`
- Cert SHA-256: `c5e68e690cb4096eb09cc8f48b25092fd2cd914fb0b0c93e34efe106b9eca34a`

> This APK is **newer** than the one recorded in `IMPLEMENTATION_STATUS.md`
> (29,314,936 bytes vs 26,593,563). Same signing key. Confirm the APK you
> upload to Myket is byte-identical to the hash above, or recapture.

## Capture device

- Samsung Galaxy A52s 5G (SM-A528B), Android 14, API 34
- 1080x2400, density 420, arm64-v8a
- Light theme, Do Not Disturb on, notifications cleared
- Screen recording at 720x1600 (see `capture.py` note on encoder sizes)

## Files

| File | Size | KB | SHA-256 |
|---|---|---|---|
| `graphics/feature-graphic-1024x500.png` | 1024x500 | 177 | `9B40693837B2ED41015E0C06FE4D344A…` |
| `graphics/screenshots/01_home.png` | 1080x1920 | 364 | `0464118E2C0ACB728C1F8E8BA36B62A2…` |
| `graphics/screenshots/02_discover.png` | 1080x1920 | 427 | `3A345FE472630C5F612212EF431FE72E…` |
| `graphics/screenshots/03_map.png` | 1080x1920 | 1058 | `5DC3F8A73E002F51E6C349C86DA792AD…` |
| `graphics/screenshots/04_place.png` | 1080x1920 | 925 | `E8BDD2AB76CB8710E94204B1221A1948…` |
| `graphics/screenshots/05_plan.png` | 1080x1920 | 291 | `228894F6918639C15578040413719BF7…` |
| `graphics/shirazyar-promo-1080x1920.mp4` | 1080x1920 | 3802 | `EDD9E71B7B2066325BCFED3A3A90D174…` |

## Not yet captured

- **Premium screen** — the app shows «قیمت از Myket دریافت نشد» because the
  product is not live in the Myket console. The screenshot must show Myket's
  runtime price string, so capture it only after billing is configured.
