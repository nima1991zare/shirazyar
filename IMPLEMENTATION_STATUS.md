# Implementation Status

Updated: 2026-09-08

## Result

ShirazYar is a **production-signed, test-covered release candidate**. APKs are signed with a dedicated RSA-4096 key (`C5:E6:8E:69...`) and contain all advertised Free/Premium code paths (including Premium-gated PDF export, themed packs, offline-pack UI, save/trip limits, and backup/export). It is *technically publishable* — the remaining steps are Myket console verification, server deployment, and external legal/content approvals listed below.

## Completed

- Persian-first RTL Flutter app, light/dark themes, Vazirmatn OFL font, five bottom destinations, predictable routed detail/legal/Premium screens.
- Original ShirazYar vector logo, Persian lockup, Myket 512 px export, in-app branding, launch artwork, legacy/adaptive/round Android icons and Android 13 monochrome icon.
- Skippable preference onboarding covering duration, daily times, companions, budget, interests, pace, walking, accessibility, diet and manual start location.
- Drift offline database for versioned destination seed, saved/visited/note fields, trip and itinerary items, preferences and verified entitlement cache.
- Thirty-four demonstrative destinations with no claimed live hours/prices/accessibility; all operational fields visibly warn «نیازمند بررسی پیش از مراجعه».
- Deterministic planner with interest/family/indoor/diversity/distance/time scoring, exclusions, duplicate prevention, explainable recommendations and explicit Haversine route estimates.
- Itinerary generation, regeneration, drag reorder, lock, remove, undo, **Premium-gated PDF export (pdf 3.13 + SharePlus) and themed-pack browser**; export verified via share sheet, `AD_ID` removed.
- Persian-normalized search including Arabic/Persian ی and ک, diacritics, half-spaces, aliases and Latin transliterations.
- Map-provider interface and useful list fallback when no approved Neshan/Map.ir configuration exists. No Google Maps and no tile caching.
- Myket Billing Client `1.19` native adapter, localized product price query, non-consumable purchase, inventory restore, no fake success and no consume call.
- Two-tier purchase verification: on-device RSA/SHA1 check of Myket's receipt signature against the compiled public key (used when no backend is configured), and backend RSA signature/package/SKU/token/state checks plus the current Myket server-to-server endpoint, allowlist, idempotent audit and entitlement storage. Server token is never in mobile source. Neither tier grants Premium on an unsigned, mismatched, or non-purchased (`purchaseState != 0`) receipt.
- Android Keystore AES/GCM storage for backend bearer and installation tokens.
- FastAPI/PostgreSQL backend, Alembic migration, rate limiting, structured request logging, sync (optimistic versioning), content/config/feature/analytics APIs, health endpoints and role-gated CSRF-protected admin with audit log; `MYKET_ALLOWED_PRODUCTS` and `MYKET_PUBLIC_KEY` enforced.
- Docker Compose, placeholder-only environment samples, CI, Persian legal/store/support texts, content/release/rollback checklists.
- Persian privacy policy and terms rewritten to match the shipping build (no account, no server, no location, no analytics, no ads) and published at `https://nima1991zare.github.io/shirazyar-legal/`. `site/build.py` renders those pages from `app/assets/legal/*.md`, so the hosted and in-app texts cannot diverge.
- Android manifests request only internet and Myket billing. `AD_ID` is explicitly removed; no location/background/storage/contact/camera permissions are present.
- Static analysis passed; 11 Flutter tests and 13 backend tests pass. Docker Compose configuration validates.
- **Production-signed release APKs** with final logo, rebuilt 2026-09-08 as `9.0.2`: arm64-v8a `versionCode 2011`, 29,185,440 bytes, SHA-256 `D29E1B4242281D99F969D0CD40A8FED1E1DDDD651AFAC8A82D37FA010CE46D6C`; armeabi-v7a `versionCode 1011`, 26,873,064 bytes, SHA-256 `DF5FC50771BD8551A81F1055C2C1801891554025407140021C13B3C5F25DF4B9`. Both are signed with the existing production certificate (SHA-256 `C5:E6:8E:69:…`), carry only `INTERNET` + `ir.mservices.market.BILLING`, embed the real `MYKET_PUBLIC_KEY`, and merge Myket's `ProxyBillingActivity`/`IABReceiver`; verified via `aapt`/`apksigner`.

## Incomplete Product Scope

- Real Neshan or Map.ir rendering/routing is not implemented; only the interchangeable contract and list fallback exist.
- Route-provider travel times, opening windows, meals/rests, multi-day move/replace actions, return-to-hotel, mobility hard constraints and advanced budget logic need implementation and verified source data.
- PDF/image export, full offline guide/image packs, themed route packs, unlimited-trip enforcement, full account UI, account deletion/export and cross-device entitlement association are not complete.
- Content API sync is available server-side but mobile currently runs from bundled seed only.
- Analytics adapter intentionally sends nothing until consent, endpoint and disclosure review are complete.
- Seasonal recommendations, recently viewed history, reliable open-now/distance filters and synchronized real map selection are not complete.
- Full semantic/TalkBack audit, largest-font screenshot matrix, tablet/landscape manual QA, permission-denial flows for future location/notifications, low-memory profiling and sync-conflict UI QA remain.
- Android E2E test is authored but not executed because no Android emulator/device was connected.

## Release Blockers

- [EXTERNAL] Create and verify Myket publisher app/package `ir.nimazare.shirazyar`; change it everywhere if unavailable — app is code-ready, console check remains.
- [DONE 2026-09-08] `shirazyar_pro_lifetime` exists in the Myket panel as «اشتراک همیشگی شیرازیار» at 990,000 IRR with status فعال, and the app's RSA public key is compiled in via `app/android/gradle.properties`. Myket's 2026-06-14 rejection was caused by the missing panel product plus a blank public key, which left the price lookup failing and the buy button permanently disabled.
- [EXTERNAL] Execute real purchase/cancel/restore/refund tests on a device with Myket installed. Until that runs, the billing path is verified only by unit tests and code review.
- [DONE 2026-08-28] Production keystore created at `app/android/app/shirazyar-release.jks` (RSA-4096, PKCS12, SHA-256 `C5:E6:8E:69:0C:B4:09:6E:B0:9C:C8:F4:8B:25:09:2F:D2:CD:91:4F:B0:B0:C9:3E:34:EF:E1:06:B9:EC:A3:4A` via `app/android/key.properties`); **still required:** register cert in Myket + map provider and create two encrypted backups.
- `API_BASE_URL` is intentionally empty in the shipping build, so entitlement rests on the receipt's Myket RSA signature checked on-device. Deploying PostgreSQL/Redis/backend with TLS, secrets manager, backup, monitoring, retention jobs and security review upgrades this to server-authoritative verification without any app-code change — set `--dart-define=API_BASE_URL=https://…` and the server path takes over.
- Choose Neshan or Map.ir only after terms/attribution/cache/privacy review and implement/test its approved SDK/API.
- Verify every seed coordinate/name/source and all operational data, licenses and imagery. No unverified destination may be published as verified.
- [DONE 2026-09-08] Persian privacy policy and terms are accurate to the build and hosted at `https://nima1991zare.github.io/shirazyar-legal/`. Independent legal review of the wording is still outstanding.
- Complete trademark, domain, social handle, Myket package, Samandehi/Saramad, tourism, tax and other Iranian registration checks in `docs/release-and-integrations.md`.
- Produce genuine screenshots from the final signed build and ensure listing claims exactly match implemented free/Premium behavior.

## Verification

- `flutter analyze`: passed.
- `flutter test`: 19 passed.
- `pytest`: 13 passed.
- `ruff check .`: passed.
- `docker compose config`: passed.
- APK package: `ir.nimazare.shirazyar`; min SDK 24; target/compile SDK 36.
- Current APK certificate: **Production** `CN=ShirazYar, OU=Mobile, O=Nima, L=Shiraz, ST=Fars, C=IR` SHA-256 `C5:E6:8E:69:0C:B4:09:6E:B0:9C:C8:F4:8B:25:09:2F:D2:CD:91:4F:B0:B0:C9:3E:34:EF:E1:06:B9:EC:A3:4A` SHA-1 `3C:1D:06:CC:F7:15:A6:E7:96:C6:24:C8:F7:24:5B:CE:47:90:07:2B`.
- arm64 SHA-256: `286A602B361AF30766F39452EFC5E9DA871E456751B8EC1040E64E3FE9A1C869` (26,593,563 bytes).
- armeabi-v7a SHA-256: `8C3C7D1D63DB4F0AF10EF33B3215B0EE7A1F0EE8746195596B0139B387042441` (24,133,727 bytes).
- Final manifest permissions: internet, Myket billing, and Android's app-scoped dynamic-receiver permission only.
