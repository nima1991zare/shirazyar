# ShirazYar / شیراز‌یار

Persian-first, offline-first Shiraz itinerary application. This repository contains the Flutter Android client, a self-hostable FastAPI backend, a server-rendered admin console, tests, and release/legal drafts.

> This source is a release candidate foundation, not a publishable artifact. See `IMPLEMENTATION_STATUS.md` and `docs/release-and-integrations.md` before any Myket upload.

## Structure

- `app/`: Flutter Android client with RTL UI, Drift data, deterministic planner, map/billing/analytics adapters.
- `backend/`: FastAPI, SQLAlchemy, Alembic, admin, Myket verification and tests.
- `docs/`: Persian legal drafts, store listing, assets, verification and release runbooks.

## Flutter

Requirements: Flutter `3.44.8` or compatible stable, Android SDK 36, JDK 17+.

```powershell
cd app
flutter pub get
dart run build_runner build
flutter analyze
flutter test
flutter build apk --release --dart-define=API_BASE_URL=https://api.example.ir
```

Runtime/build values are supplied with `--dart-define`: `APP_NAME`, `PACKAGE_NAME`, `API_BASE_URL`, `MAP_PROVIDER`, and `PREMIUM_PRODUCT_ID`. The Android `applicationId` must also be changed in Gradle if the verified package changes.

Myket's app public key is supplied to Gradle outside source control:

```powershell
$env:ORG_GRADLE_PROJECT_MYKET_PUBLIC_KEY="BASE64_APP_PUBLIC_KEY"
flutter build apk --release --dart-define=API_BASE_URL=https://api.example.ir
```

The server-to-server Myket access token must never be passed to Flutter or Gradle.

## Backend

```powershell
cd backend
python -m venv .venv
.venv\Scripts\python -m pip install -e ".[dev]"
.venv\Scripts\alembic upgrade head
.venv\Scripts\python -m pytest
.venv\Scripts\uvicorn shirazyar.main:app --reload
```

Copy values from `backend/.env.example` into a secret-managed `.env`. Do not use placeholders in production. Admin is unavailable until an Argon2 password hash and exact origin are configured.

Docker development:

```powershell
docker compose up --build
docker compose exec backend alembic upgrade head
docker compose exec backend shirazyar-seed seed/destinations.json
```

The committed seed is quarantined as unpublished/unverified by design. Content must pass `docs/content-verification.md` before publication.

## Billing

Create `shirazyar_pro_lifetime` as a **non-consumable one-time product** in Myket at **990,000 IRR**. The app never displays that configured number; it renders only Myket's localized `SkuDetails.price`. Ownership is restored from inventory and granted only after local signature checks plus the current server-to-server Myket verification endpoint succeed.

## License Notes

Vazirmatn is bundled under the SIL Open Font License in `app/assets/fonts/OFL.txt`. No destination photography or map tiles are bundled. Material icons are provided by Flutter under Flutter's licenses.

---

## 🤖 Continue with a new AI — Handoff (2026-11-08)
- **What:** ShirazYar (شیراز‌یار) — offline-first Shiraz travel/itinerary app: Flutter Android client + FastAPI backend + admin console. Release-candidate, not yet published.
- **Built with:** Flutter 3.44.8 (Drift/SQLite), Python FastAPI + SQLAlchemy + Alembic, Docker. Read `IMPLEMENTATION_STATUS.md` + `docs/release-and-integrations.md` before any Myket upload.
- **Run (app):** `cd app && flutter pub get && dart run build_runner build && flutter run`. **Run (backend):** see `backend/` (FastAPI + docker-compose).
- **Change:** `app/lib` (UI/logic), `backend/shirazyar` (API). **Do NOT touch / never commit:** store credentials, signing keys, Myket verification secrets; `.dart_tool/`, `build/`.

---

### Built by Nima Zare

**Nima Zare** — Full-Stack Developer & Product Builder · Shiraz, Iran · remote worldwide

- Portfolio: [nimabuild.podu.dev](https://nimabuild.podu.dev/)
- GitHub: [@nima1991zare](https://github.com/nima1991zare)
- LinkedIn: [nima-zare-dev](https://www.linkedin.com/in/nima-zare-dev/)
- Email: nima1991zare@gmail.com
