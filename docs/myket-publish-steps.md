# Publishing ShirazYar to Myket — ordered steps

Written 2026-09-08, against the `9.0.2` build. This is the *do-this-now* sequence.
[`release-and-integrations.md`](release-and-integrations.md) is the compliance
checklist behind it and [`myket-billing.md`](myket-billing.md) is the billing
reference; this file says what order to act in and what is genuinely blocking.

Current panel state: the app `ir.nimazare.shirazyar` exists but shows
**(غیرفعال)**, because the 1405/06/14 version was rejected for the dead
"Premium Lifetime" entry. App info itself was already approved
(«بدون تغییر (قبلا تایید شده است)»), so this is a version resubmission, not a
new listing.

---

## Phase 0 — Blockers to clear before you open the panel

These three are the ones that will get you rejected again. Everything after
Phase 0 is mechanical.

### 0.1 Test a real purchase on a real device — **required**

Nothing in this repo proves Myket returns your SKU to this signing
certificate. That is only provable on a phone.

```bash
adb install -r "app/build/app/outputs/flutter-apk/app-arm64-v8a-release.apk"
```

On a device that has Myket installed and signed in, walk through:

| Case | Expected |
|---|---|
| حساب من → Premium Lifetime | Myket's own price string appears (not «قیمت از Myket دریافت نشد») |
| Tap «خرید Premium از Myket» | Myket checkout opens showing 990,000 ریال |
| Complete the purchase | Premium activates; benefits unlock |
| Cancel at checkout | «خرید لغو شد.» and nothing unlocks |
| Uninstall, reinstall, «بازیابی خرید» | Premium comes back |
| Airplane mode | Persian error, no crash, no false unlock |
| Myket not installed | «برای خرید یا بازیابی، Myket و اینترنت لازم است.» |

If the price does not appear, the SKU is not reaching the app — recheck that
شناسه محصول is exactly `shirazyar_pro_lifetime` and وضعیت is فعال before
touching any code.

### 0.2 Host the privacy policy and terms — **DONE 2026-09-08**

Published to GitHub Pages from the public repo
`nima1991zare/shirazyar-legal`:

- سیاست حریم خصوصی — `https://nima1991zare.github.io/shirazyar-legal/privacy.html`
- شرایط استفاده — `https://nima1991zare.github.io/shirazyar-legal/terms.html`

Both texts were rewritten first, because the previous drafts described things
the app does not do — a «نزدیک من» location feature and an optional account on
a self-hosted server. The build requests no location permission and has no
backend, so the old text over-disclosed collection that cannot happen, which a
reviewer comparing policy against declared permissions would flag.

`site/build.py` renders the pages from `app/assets/legal/*.md`, so the hosted
text and the in-app «حریم خصوصی» screen cannot drift apart. After editing the
markdown, re-run it and push `site/` to that repo.

### 0.3 Capture the Premium screenshot — **required if you show Premium in the listing**

[`store/MANIFEST.md`](../store/MANIFEST.md) records that this screenshot was
never taken, because the product was not live. It is live now. Capture it from
the signed `9.0.2` build so the screenshot shows Myket's real price string —
a screenshot with a hardcoded or missing price is itself a rejection reason.

The other five screenshots and the feature graphic were captured from `9.0.0`
and are still accurate. Recapture any screen whose UI changed.

---

## Phase 1 — Produce the artifact you will actually upload

1. Confirm the public key is in place — `MYKET_PUBLIC_KEY` in
   [`app/android/gradle.properties`](../app/android/gradle.properties). It is a
   verification key, not a secret; the server's `MYKET_ACCESS_TOKEN` must never
   go here.
2. Bump `version:` in `app/pubspec.yaml` if you changed anything after 9.0.2.
3. Build:

```bash
cd app && flutter build apk --release --split-per-abi
```

4. Verify what you built, do not assume:

```bash
"$LOCALAPPDATA/Android/Sdk/build-tools/36.0.0/aapt.exe" dump badging app/build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

Confirm `package='ir.nimazare.shirazyar'`, the versionCode is higher than the
last uploaded one, and permissions are only `INTERNET` +
`ir.mservices.market.BILLING`.

```bash
"$LOCALAPPDATA/Android/Sdk/build-tools/36.0.0/apksigner.bat" verify --print-certs app/build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

The certificate SHA-256 **must** be `c5e68e69…a34a`. A different key means
Myket will refuse the update and you may lose the listing.

5. Record the SHA-256 of each APK you upload in
   [`IMPLEMENTATION_STATUS.md`](../IMPLEMENTATION_STATUS.md), so you can later
   prove which bytes were reviewed.

Current 9.0.2 artifacts:

| File | versionCode | Bytes | SHA-256 |
|---|---|---|---|
| `app-arm64-v8a-release.apk` | 2011 | 29,185,440 | `D29E1B4242281D99F969D0CD40A8FED1E1DDDD651AFAC8A82D37FA010CE46D6C` |
| `app-armeabi-v7a-release.apk` | 1011 | 26,873,064 | `DF5FC50771BD8551A81F1055C2C1801891554025407140021C13B3C5F25DF4B9` |

(Rebuilt 2026-09-08 after the legal texts changed; the bundled markdown ships
inside the APK, so the earlier hashes are stale.)

`--split-per-abi` also emits an x86_64 APK (versionCode 4011). Upload it only
if you want emulator/Chromebook coverage; the two ARM builds cover real phones.

---

## Phase 2 — Panel: مدیریت برنامه → اطلاعات پایه

App info was already approved, so change only what is now wrong:

- **پیوند سیاست حریم خصوصی** — `https://nima1991zare.github.io/shirazyar-legal/privacy.html`
- **ایمیل پشتیبانی** — `Nima1991zare@gmail.com`, matching
  `AppConfig.supportEmail` and the in-app support screen.
- **دسته‌بندی و رده سنی** — answer Myket's questionnaire from actual behaviour.
- **اعلام خرید درون‌برنامه‌ای** — must be declared. It is now true.
- **اعلام دسترسی‌ها** — internet and Myket billing only. There is no location,
  storage, camera, contacts, or advertising ID permission; say so plainly.

Do not restate marketing claims the build does not deliver. The claim rules in
[`myket-listing-fa.md`](myket-listing-fa.md) are strict for a reason: the
reviewer opens the app and checks.

---

## Phase 3 — Panel: محصولات درون‌برنامه‌ای

Already done — verify, don't redo:

| Field | Value |
|---|---|
| شناسه محصول | `shirazyar_pro_lifetime` |
| عنوان محصول | اشتراک همیشگی شیرازیار |
| قیمت | 990,000 ریال |
| وضعیت | فعال |

The شناسه must stay identical forever. Changing it orphans every purchase
already made.

---

## Phase 4 — Panel: لیست بسته‌ها (نسخه‌ها)

1. Upload `app-arm64-v8a-release.apk` and `app-armeabi-v7a-release.apk`.
2. Write the changelog («یادداشت تغییرات») truthfully. For this version, it is
   about the purchase flow working — do not promise offline maps, booking, or
   anything else the build does not do.
3. In the review note, paste the text from
   [`myket-review-reply-fa.md`](myket-review-reply-fa.md). It tells the reviewer
   exactly what was wrong and what changed, which is what gets a re-review moving.
4. Submit for review («ارسال برای بررسی»).

---

## Phase 5 — After approval

1. Install the **published** APK from Myket, not your local file, and buy
   Premium once with a real account. A store-installed build is the only way to
   test the real licensing path end to end.
2. Confirm the purchase appears in پنل → تراکنش‌ها.
3. Make two encrypted backups of `shirazyar-release.jks` and its passwords, in
   separate places. This is still an open item in the runbook. Losing that key
   means you can never update this listing again.
4. Watch نظر کاربران and the support mailbox for the first week.

---

## Known gaps you are shipping with

State these to yourself honestly before you submit — none of them block
approval, but they are real:

- **Entitlement is verified on-device, not on a server.** `API_BASE_URL` is
  empty, so a rooted device that patches the APK could fake Premium. Deploying
  the backend and rebuilding with `--dart-define=API_BASE_URL=https://…`
  upgrades this with no code change.
- **Refunds do not revoke Premium.** Deliberate: revoking on a failed lookup
  would strip paying users who are merely offline.
- **No real map provider.** Neshan/Map.ir are unselected; the app uses an
  OpenStreetMap tile view with a list fallback. Never call it an offline map.
- **Destination content is demonstrative.** Operational fields carry the
  «نیازمند بررسی پیش از مراجعه» warning. Do not claim verified hours or prices.
- **Trademark, domain, and Iranian registration checks** in the runbook are
  still open.
