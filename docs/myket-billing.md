# Myket Billing Integration

Verified against official Myket Billing Client `1.19` and current Persian server-validation documentation on 2026-08-27. Recheck before release.

## Product

- Product ID: `shirazyar_pro_lifetime`
- Type: non-consumable, one-time purchase
- Publisher-panel amount: `990000` IRR (99,000 toman)
- UI price: only `SkuDetails.price` returned by Myket; never the panel amount above
- Never call consume for this product

## Mobile flow

1. Supply the app-specific public key as `ORG_GRADLE_PROJECT_MYKET_PUBLIC_KEY`; it is compiled as `BuildConfig.MYKET_PUBLIC_KEY` and must match package/signature configuration.
2. `MainActivity` initializes `IabHelper`, queries inventory with SKU details, and returns Myket's localized price over a MethodChannel.
3. Purchase and restore both return `productId`, token, exact original JSON, and signature to Dart.
4. Dart sends those fields to the ShirazYar backend with a bearer token and idempotency key.
5. Drift caches Premium only after `{verified: true}` from the backend. Missing Myket, public key, network, backend, token, signature, or valid provider response never unlocks Premium.
6. Startup and the visible «بازیابی خرید» action query inventory again. Reinstall therefore revalidates current Myket ownership.

## Panel state

Created 1405/06/15 in the Myket publisher panel under محصولات درون‌برنامه‌ای:

| Panel field | Value |
|---|---|
| شناسه محصول | `shirazyar_pro_lifetime` (must equal `AppConfig.premiumProductId`) |
| عنوان محصول | اشتراک همیشگی شیرازیار |
| قیمت | 990,000 ریال |
| وضعیت | فعال |

The app's RSA public key from the same panel lives in `app/android/gradle.properties` as `MYKET_PUBLIC_KEY`. It is a verification key, not a secret; the server's `MYKET_ACCESS_TOKEN` never enters the APK.

## Verification tiers

`BillingRepository._verify` picks a tier from `AppConfig.apiBaseUrl`:

- **Empty (current shipping build).** `MainActivity.verifySignature` re-checks the receipt's SHA1withRSA signature against `BuildConfig.MYKET_PUBLIC_KEY` and reports the result as `verified`. Dart grants Premium only when that flag is true, the SKU matches, the token and signature are non-empty, and the receipt's `purchaseState` is exactly `0`.
- **Set.** The backend is authoritative and performs the server-to-server call below; the on-device flag is not sufficient on its own.

Moving between tiers is a build flag (`--dart-define=API_BASE_URL=…`), not a code change. On-device verification is weaker against a rooted device that patches the APK, which is the accepted trade-off for shipping without a deployed backend.

## Server flow

The backend first checks the RSA/SHA1 signature required by Billing Client 1.19 over the exact original JSON, then validates package, product, token, completed state and allowlist. It next calls:

```http
POST https://developer.myket.ir/api/partners/applications/{PACKAGE}/purchases/products/{SKU}/verify
X-Access-Token: SERVER_SECRET
Content-Type: application/json

{"tokenId":"PURCHASE_TOKEN"}
```

Only exact `purchaseState == 0` grants an idempotent entitlement. The access token is set only as `MYKET_ACCESS_TOKEN` on the server and must never enter the APK, CI logs, crash reports, or source control.

Official references:

- https://github.com/myketstore/myket-billing-client/releases/tag/1.19
- https://myket.ir/kb/pages/java/
- https://myket.ir/kb/pages/server-to-server-payment-validation-api/
- https://myket.ir/kb/pages/security-recommendations/

## Required test evidence

- Myket-installed and not-installed states
- Localized price exactly matching checkout
- cancellation, offline, provider timeout and unavailable SKU
- successful purchase with server audit and permanent entitlement
- duplicate callback/idempotency
- restore after reinstall and Myket account change
- refund/revocation behavior confirmed with Myket support
- production certificate/package/public-key matching

No sandbox mechanism was found in public documentation. Use Myket's documented pre-release low-price test procedure only after publisher approval, then restore the final panel amount and verify it before launch.
