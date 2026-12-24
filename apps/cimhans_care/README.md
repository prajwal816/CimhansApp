# CIMHANS Care app (Flutter)

One Flutter app for Android, iOS and web, with separate parent, therapist and admin shells.
Rules for every change: [`AGENTS.md`](../../AGENTS.md). Status and acceptance criteria:
[`docs/08-milestones.md`](../../docs/08-milestones.md) (M01-B).

**Not production-ready.** Sign-in (M02) works in `dev` against the Firebase Auth emulator and is
verified on the web and on an Android phone (M03.5); iOS has not run on a device yet. `staging`
and `prod` builds cannot sign in until CIMHANS has its Firebase projects (D3). After sign-in the
server decides the shell; each shell opens on its dashboard (M03). The clinic management screens
(M04: children, directory, My Patients, the admin's patients, guardians, employees, allocation,
services, clinic settings and audit log) are verified on the web and on an Android phone (the
last phone-run fixes by tests only); pages of later milestones are placeholders. `dev` builds
also have a design gallery and a diagnostics screen.

## Requirements

- Flutter **3.50.3** (stable). Material widgets come from `package:material_ui`
  (ADR-013 in `docs/02-architecture.md`).
- For sign-in in `dev`: the Firebase Auth emulator and the backend on `http://localhost:3000`
  (`config/README.md`). The diagnostics screen needs the backend too.
- For Android: the Android SDK with Platform 36 (the Firebase plugins also need Platform 34; the
  first build downloads it), Build-Tools 36.0.0 and NDK 28.2.13676358. Gradle runs on Java 17
  (CI) or on Android Studio's bundled JDK 25 (verified on Windows).

## Run

```bash
flutter pub get                                              # also generates the localisations
flutter run -d chrome --dart-define-from-file=config/dev.json   # web, on http://localhost:8080
flutter run --flavor dev --dart-define-from-file=config/dev.json # Android: phone or emulator, see below
```

Every run and build gets one configuration file (`config/README.md`). Android builds also need
the matching `--flavor`. A phone on USB first needs `adb reverse` for the API and the Auth
emulator: `docs/operations/android-device-testing.md`. iOS flavors are not set up yet (they need Xcode on macOS).

## Test

```bash
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test                                    # all tests, including the golden images
flutter test --update-goldens test/golden       # after an intended visual change; review every image
```

- Golden images (`test/golden/goldens/`) are compared pixel by pixel only on the operating
  system that produced them (currently Windows, see `GOLDEN_PLATFORM`); elsewhere they are still
  rendered, so layout errors fail the tests (ADR-015).
- Only the golden tests load the real fonts (`test/golden/flutter_test_config.dart`); the other
  tests use Flutter's test font on purpose.
- `test/design_system/source_rules_test.dart` enforces rules a reviewer could miss: no colour or
  font-size literals outside `lib/core/design_system/`, no hard-coded interface text, no browser
  storage, no analytics SDKs, no role switcher, no third-party requests on the web.
- The sign-in tests use a fake identity provider and a fake API (`test/helpers/`). The real
  Firebase SDK, API and database meet only in the browser check of the web build
  (`infrastructure/local/web-check/README.md`), which found faults the fakes could not.

## Generated code (never edit by hand)

| What | Source | Regenerate | Check (CI) |
|---|---|---|---|
| `lib/l10n/generated/` | `lib/l10n/app_en.arb` | `flutter gen-l10n` | the same, then no changes |
| `packages/cimhans_api/lib/src/generated/` | `contracts/openapi.json` | `tool/generate_api_client.sh` (or `.ps1`) | `tool/generate_api_client.sh --check` |

## Release builds

```bash
tool/build_release.sh web staging          # or: tool/build_release.ps1 -Target web -Environment staging
```

The script runs `tool/check_branding.dart` first and **stops until the official CIMHANS logo
files exist** (decision D1, `assets/branding/README.md`). Developer tools are not compiled into
`staging` or `prod` builds. Web builds bundle CanvasKit (`--no-web-resources-cdn`) so that the app
loads nothing from third-party servers (ADR-016).

Placeholders to replace before a store release: the application id `com.example.cimhans_care`
and the iOS bundle identifier (to be confirmed by CIMHANS), the black placeholder app icons
(D1), and the release signing keys (M10).
