# Myket store asset specifications

> **[INTERNAL SPEC] [EXTERNAL APPROVAL]** These are production working masters, not a claim about current Myket upload limits. Confirm Myket's current dimensions, format, count, file-size, transparency, and content rules in its publisher panel before export. Keep editable masters and hashes of submitted files.

## Authenticity gate

The current build has genuine ShirazYar MVP screens, but screenshots must still be captured from the final production-signed release candidate using representative, verified data. Do not use Figma-only screens, fabricated reviews, fake status bars, unimplemented features, altered prices, or map tiles without the provider's required attribution.

Capture at least these three distinct genuine screens:

| # | Required release-candidate screen | What must be visible | Suggested Persian caption outside UI |
|---|---|---|---|
| 1 | Explore/Home | Real Shiraz place cards, Persian RTL hierarchy, working search/filter state | «شیراز را بر اساس حال‌وهوای سفرت کشف کن» |
| 2 | Place detail + map | One verified place, source/last-reviewed date, map marker and provider attribution | «جزئیات هر مکان را پیش از حرکت بررسی کن» |
| 3 | Trip planner/itinerary | A real saved plan with ordered stops and working edit state | «بازدیدهای روزت را ساده کنار هم بچین» |

Optional fourth screen: the working Premium purchase panel. It must show the price string returned by Myket at runtime, never a manually composited or hardcoded `990,000 IRR` label.

## Screenshot capture

- Working master: portrait `1080 × 1920 px`, sRGB PNG, with no device frame; export alternatives only if the current Myket panel requires them.
- Use one supported Android phone profile and consistent status/navigation bars across the set.
- Keep essential UI and caption text inside a 72 px inset from every edge of the working master.
- Capture RTL Persian with production fonts, no debug banner, test IDs, personal notifications, email, precise user location, or purchase token.
- Use realistic but non-personal itinerary data. Verify every displayed venue fact on capture day.
- If captions are added, preserve the genuine screen without retouching the app state and keep captions short with high contrast.
- Test legibility at store thumbnail size and inspect on a narrow phone.
- Archive the signed build version, device profile, capture date, source image, exported image, and SHA-256 hash.

## Feature graphic

- Working master: `1024 × 500 px`, sRGB PNG/JPEG. Confirm the accepted Myket ratio and format before submission.
- Visual direction: editorial Persian-first composition using Shiraz cues such as cypress, orange blossom, tile geometry, Eram garden, or Vakil architecture. Do not use Persepolis as if it were inside Shiraz city.
- Include the approved wordmark «شیراز‌یار» and one short value line at most. Avoid price, rankings, Myket endorsement, unverifiable superlatives, tiny UI, and legal copy.
- Protect a central safe area of at least 80 px horizontally and 50 px vertically in the working master; create crop proofs for likely placements.
- Use only commissioned, owned, public-domain, or explicitly licensed photography/illustration. Retain model/property releases where applicable.
- Preserve required map/provider or photographer attribution when the license requires it; if attribution cannot remain legible, use another asset.

## App and store icon

- Editable vector master on a square artboard; store export working master `512 × 512 px` sRGB PNG. Confirm Myket format and transparency rules.
- Android adaptive icon: separate foreground and background layers plus a monochrome icon where supported. Test circle, squircle, rounded-square, and extreme OEM masks.
- Keep the core mark within the central safe zone; no text, fine tile detail, photo, mock badge, drop-shadow baked for a specific mask, or Myket/third-party logo.
- Approved working direction: a geometric cypress in a turquoise tile frame, with a route-shaped Y and bitter-orange dot. Master and exports are in `app/assets/brand/`. Trademark/similarity checks are still required before release.
- Replace the current default Flutter launcher icon before release and verify every density bucket and launcher preview.

## Asset sign-off

- [ ] Screens are from the exact signed candidate submitted to Myket.
- [ ] At least three screens are distinct, functional, and genuinely implemented.
- [ ] Persian copy, contrast, RTL, dates, and numerals are reviewed.
- [ ] Map attribution and image/font licenses are evidenced.
- [ ] Premium screenshot uses Myket's localized runtime price.
- [ ] No unsupported claim, private data, competitor mark, or authority endorsement appears.
- [ ] Myket's current technical checks pass in the publisher panel.
- [ ] Nima approves source and exported assets.
