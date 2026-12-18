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

- The files are copied to `apps/cimhans_care/assets/branding/` and shown on black only: splash
  screen, signed-in app bars, app icon (symbol on black), store listings.
- Development builds without the files show the text "CIMHANS Care" in place of the logo, with no
  substitute graphic.
- Release builds fail if the files are missing, so the app can never ship without the real logo.
- Accessible name of the logo image: "CIMHANS".
