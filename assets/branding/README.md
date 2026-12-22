# Branding: the official CIMHANS logo

CIMHANS Care uses **only the official CIMHANS logo**: a white graphical symbol and white
"CIMHANS" lettering on a black background. It must not be redesigned, redrawn, recoloured,
traced, approximated by AI image tools, or replaced with a generic healthcare logo.

**Status: logo files not yet supplied** (decision D1 in `docs/00-plan-review.md`). This folder
intentionally contains no artwork.

## Files needed from CIMHANS

| File | Use |
|---|---|
| `cimhans-logo.svg` | Full logo (symbol + lettering), white on transparent, vector |
| `cimhans-logo-1024.png` | The same, 1024 px wide, transparent background |
| `cimhans-symbol.svg` | Symbol only, white on transparent, for app icons and small spaces |
| `cimhans-symbol-1024.png` | The same, 1024 × 1024 px |
| Usage guidance, if CIMHANS has any | Clear space, minimum size, colours |

The files should come directly from CIMHANS (or its designer) in original quality, together with
confirmation that CIMHANS may use them in the app and in store listings.

## How the app uses them (from M01-B)

- The files are shown on black only: splash screen, signed-in app bars, app icon (symbol on
  black), store listings. Accessible name of the logo image: "CIMHANS".
- Until they arrive, every build shows the text "CIMHANS Care" in place of the logo, with no
  substitute graphic. The app icons and the web favicon are plain black squares: the Flutter
  template's logo icons were replaced so that no other logo artwork exists in the app.
- Release builds stop if the files are missing (`apps/cimhans_care/tool/build_release.*` runs
  `dart run tool/check_branding.dart` first), so the app can never ship without the real logo.

When the files arrive:

1. Put the four files above in this folder, unchanged.
2. Copy `cimhans-logo-1024.png` and `cimhans-symbol-1024.png` unchanged to
   `apps/cimhans_care/assets/branding/` (the app bundles those two; the check compares them byte
   for byte with the originals here).
3. Make the app icons from `cimhans-symbol` on black, without changing the symbol: Android
   `android/app/src/main/res/mipmap-*/ic_launcher.png`, iOS
   `ios/Runner/Assets.xcassets/AppIcon.appiconset/`, web `web/favicon.png` and `web/icons/`.
   Ask CIMHANS (or its designer) to approve the result.
4. In `apps/cimhans_care`, run `dart run tool/check_branding.dart` (it must pass). Then delete
   the test "the real repository has no logo artwork yet" in
   `test/tool/check_branding_test.dart`, make `brandAssetsAvailable` default to `true` in
   `test/helpers/test_app.dart`, regenerate the golden images
   (`flutter test --update-goldens test/golden`) and review every changed image.
5. Update decision D1 in `docs/00-plan-review.md` and criterion B6 in `docs/08-milestones.md`.
