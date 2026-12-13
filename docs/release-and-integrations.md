# Release and integrations runbook

> **Not production-ready.** All unchecked items are pending. Items marked **[EXTERNAL APPROVAL]** require evidence from the named third party or qualified adviser; this file itself is not approval.

## Identity, rights, and Iranian registrations

- [ ] **[EXTERNAL APPROVAL] Trademark:** search Persian/Latin variants (`شیراز‌یار`, `شیراز یار`, `ShirazYar`) and confusingly similar marks; have Iranian IP counsel select classes and file with the competent Iranian intellectual-property authority. Do not use ® or claim registration before a certificate.
- [ ] **[EXTERNAL APPROVAL] Domain:** check and register appropriate `.ir` and other domains through IRNIC/accredited channels under the correct legal owner; secure the IRNIC handle, registrar account, renewal, DNS, and recovery email. Registration availability is not trademark clearance.
- [ ] **[EXTERNAL APPROVAL] Social:** reserve approved handles on relevant networks, confirm each platform's availability/terms and Iranian legal accessibility, enable MFA, record owner/recovery codes, and avoid implying verification.
- [ ] **[EXTERNAL APPROVAL] Myket publisher:** verify Nima's publisher identity, contact, bank/settlement and tax details, authority to publish, current developer agreement, content rating, privacy disclosures, and support details.
- [ ] **[EXTERNAL APPROVAL] Iranian compliance:** obtain advice on tax registration/invoicing, consumer/e-commerce duties, applicable Ministry of Culture and Islamic Guidance/Samandehi requirements, and whether an eNamad is required for any public website or direct commerce.
- [ ] **[EXTERNAL APPROVAL] Tourism scope:** confirm with Iranian counsel/competent tourism authority whether any license is needed. Do not offer booking, tours, agency services, or call ShirazYar an official tourism service without authorization.
- [ ] Archive applications, receipts, decisions, expiry/renewal dates, account owner, and adviser opinion. “Pending” is not “registered.”

## Package and Myket listing verification

- [ ] Confirm `ir.nimazare.shirazyar` is available/controlled in Nima's Myket console and is the intended permanent application ID. It currently exists only as a repository configuration.
- [ ] Search Myket for conflicting or prior ShirazYar packages and resolve ownership before building purchase history on this ID.
- [ ] Match package, publisher, app label, privacy URL, support email, version code/name, signing certificate SHA-256, and billing product to the console.
- [ ] Verify the current Myket-accepted artifact type, target SDK, API policies, size/ABI requirements, permissions declaration, content rating, and data disclosure from official current documentation.
- [ ] Submit only the screenshots and copy that match the signed artifact; retain the uploaded package hash and Myket review result.

## Myket billing integration

**[INTERNAL SPEC]** Product: non-consumable `shirazyar_pro_lifetime` (final product ID must be frozen before sale). Panel price: **990,000 IRR**.

**[RELEASE BLOCKER]** The app UI must query Myket product details and render Myket's localized price string and currency exactly. Never hardcode `990,000 IRR`, convert rial/toman, insert separators, or infer currency in customer-facing UI. Confirm the console's price unit and checkout amount with a sandbox/test purchase before launch.

- [ ] Reverify the current official Myket billing SDK before release. Version `1.19` (released 2026-01-05) was verified on 2026-08-27 and is currently pinned. Follow Myket licensing/testing rules and do not assume Google Play Billing behavior is identical.
- [ ] Verify server calls use `POST https://developer.myket.ir/api/partners/applications/{PACKAGE_NAME}/purchases/products/{SKU_ID}/verify`, `X-Access-Token`, and `{"tokenId":"..."}` against current Persian Myket documentation. Keep the token server-side only.
- [ ] Keep product ID, package name, and signing identity consistent across test and production configuration.
- [ ] Model states explicitly: unavailable, loading, ready, launched, pending, purchased, acknowledged/verified, cancelled, failed, refunded/revoked, and restored.
- [ ] Grant Premium only after authentic purchase verification. Prefer server-side verification where supported; protect credentials server-side and make processing idempotent by purchase token/order reference.
- [ ] Bind entitlement to the validated package, product, purchase state, signature, and Myket account semantics. Hash sensitive transaction references in logs and reject replay.
- [ ] Reconcile purchase updates at startup/resume and provide a visible «بازیابی خرید» action. Network timeout must not turn failure into success or trigger duplicate checkout.
- [ ] Define offline grace conservatively and test clock changes, reinstall, cache clear, device change, account change, pending completion, duplicate callbacks, refund, revocation, and service outage.
- [ ] Show terms/privacy before purchase and explain exactly which implemented capabilities Premium unlocks. Do not use a preselected purchase or misleading close/discount treatment.
- [ ] Use Myket test accounts/sandbox where provided. Never make an unapproved real purchase to test production.
- [ ] Record test evidence: localized price screenshot, Myket receipt, entitlement transition, restore, refund/revoke, logs with secrets redacted, and reviewer/date.

## Neshan / Map.ir configuration

Select one primary provider only after technical, privacy, commercial, attribution, cache, geocoding, and SLA review. A fallback provider requires separate approval and must not receive user data silently.

| Gate | Neshan | Map.ir |
|---|---|---|
| Developer/business account belongs to Nima | Pending external approval | Pending external approval |
| Android SDK/API terms and pricing archived | Pending | Pending |
| Package/signing restrictions configured | Pending | Pending |
| Attribution wording/logo approved and visible | Pending | Pending |
| Geocoding/routing/tile cache limits documented | Pending | Pending |
| Privacy, hosting region, retention, sub-processors reviewed | Pending | Pending |
| Quota alerts, spend cap, outage contact, key rotation tested | Pending | Pending |

Implementation requirements:

- [ ] Use separate development/staging/production keys. Restrict Android keys by package and production certificate where supported; restrict server keys by IP/service identity.
- [ ] Never commit unrestricted secrets or embed server-secret APIs in the APK. Assume extractable mobile keys need provider-side restrictions.
- [ ] Keep provider attribution visible on every required map view and in screenshots; do not cover it with controls.
- [ ] Request foreground location only after an in-context explanation. Provide manual city browsing when denied and avoid background location unless separately approved.
- [ ] Send minimum precision and fields. Do not put user identifiers, emails, itinerary names, or purchase IDs into search queries.
- [ ] Follow provider rules for tile/offline caching, geocoding storage, derivative databases, screenshots, and route display.
- [ ] Handle denied permission, no GPS, no network, quota exceeded, key rejected, empty result, bad coordinates, and provider outage in Persian without crashing.
- [ ] Monitor usage without logging precise location; alert before quota exhaustion and document key rotation/disable steps.

## Android production signing

**Production signing configured (2026-08-28).** Release APKs now use a dedicated RSA-4096 PKCS12 keystore at `app/android/app/shirazyar-release.jks` via excluded `app/android/key.properties`. Debug signing is no longer used; backups and Myket registration below remain verification steps.

- [x] Generate a dedicated release/upload keystore — `app/android/app/shirazyar-release.jks` RSA-4096, validity 9125 days, alias `shirazyar`, SHA-256 `C5:E6:8E:69:0C:B4:09:6E:B0:9C:C8:F4:8B:25:09:2F:D2:CD:91:4F:B0:B0:C9:3E:34:EF:E1:06:B9:EC:A3:4A` (valid 2026-08-28 to 2051-08-22) on a trusted offline/admin-controlled system using approved modern algorithms and validity.
- [x] Store keystore, passwords — `app/android/key.properties` is git-ignored; storePassword/keyPassword generated 24-char and not logged. Two encrypted backups still required before publish., aliases, and recovery instructions in separate encrypted secret systems; never in source control, chat, APK, or ordinary cloud folders.
- [ ] Keep at least two tested encrypted backups under Nima's control, with an access log and recovery drill.
- [x] Configure Gradle/CI through excluded properties — `app/android/app/build.gradle.kts` reads `key.properties` and `MYKET_PUBLIC_KEY` via `ORG_GRADLE_PROJECT_MYKET_PUBLIC_KEY`, never logged. or secret injection. Ensure logs do not print credentials.
- [x] Record certificate SHA-256/SHA-1 — SHA-256 `C5:E6:8E:69:0C:B4:09:6E:B0:9C:C8:F4:8B:25:09:2F:D2:CD:91:4F:B0:B0:C9:3E:34:EF:E1:06:B9:EC:A3:4A`, SHA-1 `3C:1D:06:CC:F7:15:A6:E7:96:C6:24:C8:F7:24:5B:CE:47:90:07:2B`, APK hash `286A602B361AF30766F39452EFC5E9DA871E456751B8EC1040E64E3FE9A1C869` (arm64 26.1 MB), `8C3C7D1D63DB4F0AF10EF33B3215B0EE7A1F0EE8746195596B0139B387042441` (arm 23.8 MB) as needed, validity, alias, package, creation date, backup locations, and Myket console registration.
- [ ] Confirm Myket's key-upgrade/app-signing options before first release; losing the accepted signing key may prevent updates.
- [x] Build the format currently required by Myket — release APK `ir.nimazare.shirazyar` minSdk 24 targetSdk 36, permissions `INTERNET`+`BILLING` only, verified via `aapt`/`apksigner` on 2026-08-28, then inspect the release artifact for package, version, SDKs, ABIs, permissions, debuggable flag, cleartext traffic, embedded keys, labels, and signature.
- [ ] Install the exact signed artifact on clean supported devices; test upgrade from prior signed release and preserve user data/entitlement.
- [ ] Publish and archive SHA-256 hashes, mapping/symbol files where generated, dependency lockfile, SBOM, build logs, source revision, and signed artifact with restricted access.

## Release checklist

### Product and quality

- [ ] The app is no longer the Flutter counter demo; all listing claims and at least three genuine screens pass end-to-end tests.
- [ ] Persian RTL, font scaling, TalkBack labels, contrast, keyboard, low-memory, rotation, offline, slow network, and supported Android versions pass.
- [ ] Content passes [`content-verification.md`](content-verification.md); sources and media licenses are archived.
- [ ] No debug menu, test endpoint, placeholder, personal data, broad permission, secret, or production-unsafe logging remains.
- [ ] Crash-free smoke tests cover first launch, browse, map, itinerary, Premium, restore, privacy controls, and support links.

### Legal, store, and operations

- [ ] Legal drafts are approved, dated, publicly hosted over HTTPS, versioned, and reachable in-app before relevant processing/purchase.
- [ ] Actual collection, Android permissions, SDKs, processors, retention, and Myket disclosures agree.
- [ ] Trademark/domain/social/Myket package checks and applicable Iranian registrations in this runbook have evidence; unresolved items are explicitly accepted by Nima and counsel where lawful.
- [ ] Myket billing, localized price, selected map provider, production signing, support mailbox, monitoring, backup, restore, content kill switch, and key rotation are tested.
- [ ] Store listing, feature graphic, icon, screenshots, rating, category, changelog, privacy URL, email, and package/signature are checked in the final Myket preview.
- [ ] Nima records go/no-go approval, artifact hash, rollout plan, on-call contact, metrics baseline, rollback threshold, and review result.

## Incident rollback

### Triggers

- Security/privacy exposure, leaked provider/signing/billing secret, invalid entitlement grant, repeated charge risk, widespread startup/map failure, unsafe content, incorrect signing/package, or legal/provider takedown.

### First response

1. Assign incident lead (default: Nima), timestamp the incident, preserve redacted evidence, and classify user/payment/safety impact.
2. Stop rollout or unpublish/replace the release through Myket as available. **[EXTERNAL APPROVAL]** Verify Myket's exact halt/rollback mechanisms before launch; do not assume an installed APK can be remotely removed.
3. Disable the affected feature with a previously tested server/content kill switch. Do not revoke legitimate Premium access merely because checkout is paused.
4. For duplicate charge or false entitlement risk, disable new checkout, preserve restore/read-only entitlement where safe, and reconcile with Myket.
5. For a map-key leak, restrict/revoke and rotate the key, check abnormal usage, then release corrected configuration. For a signing-key event, isolate the key and contact Myket before any replacement attempt.
6. Hide unsafe place content server-side, replace bad route/source data, and show a Persian status message when the service is degraded.
7. Notify Myket, map provider, counsel, authorities, and affected users when contract or law requires it. Content and timing require external legal approval.

### Recovery

- Prefer a forward-fixed build signed with the accepted production key and a higher version code. Re-submit the last known-good source only as a new valid artifact if Myket permits; never downgrade data schemas blindly.
- Test clean install, upgrade, database migration, billing restore/revoke, map configuration, and policy links before resumed rollout.
- Compare metrics to baseline, expand rollout gradually where Myket supports it, and keep incident monitoring active.
- Complete a blameless review with root cause, impact, timeline, user remediation, evidence, owners, deadlines, and updates to tests/runbooks.

### Rollback drill evidence

- [ ] Myket stop/update contact and permissions tested by Nima.
- [ ] Feature/content kill switches tested without app release.
- [ ] Billing pause does not remove valid entitlements.
- [ ] Map key rotates without exposing replacement credentials.
- [ ] Backup restore reapplies deletion requests and preserves schema compatibility.
- [ ] Support has approved Persian incident messages and escalation contacts.
