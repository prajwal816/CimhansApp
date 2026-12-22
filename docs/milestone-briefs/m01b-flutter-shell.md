# Milestone brief · M01-B Flutter shell and design system

Work in the repository root. `AGENTS.md` rules apply and take precedence.

## Goal

Create the single Flutter app `apps/cimhans_care` (Android, iOS, web) with the design system, the
three role shells, routing that can never switch roles, localisation, the generated API client, and
CI checks. No sign-in yet (M02) and no business features.

## Read first

- `AGENTS.md`
- `docs/08-milestones.md` § M01-B (acceptance criteria B1–B8)
- `docs/06-ui-spec.md` (all of it), `docs/07-directory-structure.md`
- `docs/02-architecture.md` §5, `assets/branding/README.md`

## Before you start

- `git switch main && git switch -c m01b-flutter-shell`
- Install the current stable Flutter SDK. Record `flutter --version` in the report.
- Check M01-A still passes: in `backend/`, `npm ci && npm test && npm run openapi:check`.

## Steps (one commit each)

1. **Create the app:** `flutter create --project-name cimhans_care --platforms android,ios,web
   apps/cimhans_care`. Keep the default `com.example` application id and bundle identifier: the
   real id is confirmed by CIMHANS before M10 (the stores refuse `com.example`, which prevents an
   accidental release). Enable strict analysis (`flutter_lints` plus stricter rules).
2. **Configurations:** `config/dev.json`, `config/staging.json`, `config/prod.json` read with
   `--dart-define-from-file` (API base URL, environment name, flags). No secrets in them. Add
   Android/iOS flavors so the three can be installed side by side.
3. **Design system** in `lib/core/design_system/`: tokens exactly as `06-ui-spec.md` §3–4 (colours,
   type scale, spacing, radius), light and dark `ThemeData` (Material 3), and components: app bar
   with logo slot, card, status chip (icon + text + colour), buttons, text field with visible label
   and error text, empty/error/offline states, confirmation dialog. Bundle Noto Sans (+ Telugu and
   Devanagari) under `assets/fonts/` with the OFL licence file; no runtime font downloads.
4. **Logo handling:** a `BrandLogo` widget that shows the official asset when present and the text
   "CIMHANS Care" otherwise. Add `tool/check_branding.dart`, which fails when the files listed in
   `assets/branding/README.md` are missing; release builds go through `tool/build_release.sh` and
   `tool/build_release.ps1`, which run it first. Test the checker with temporary dummy files. Do not
   create, draw or download any logo artwork.
5. **Routing and shells** (go_router + Riverpod): `/parent`, `/therapist`, `/admin` trees with the
   navigation of `06-ui-spec.md` §5 (bottom bar, rail, side navigation by width) and placeholder
   pages titled by destination. A redirect guard takes the account type from the session (signed
   out until M02) and sends any other tree to the user's own home. There is no role switcher. A
   design gallery route showing components and shells with synthetic data exists only when the
   environment is `dev`, and is not registered in `staging` and `prod`.
6. **Localisation:** `flutter gen-l10n` with `lib/l10n/app_en.arb`; every visible string from ARB.
7. **API client:** generate `packages/cimhans_api` from `contracts/openapi.json` with a pure-Dart
   generator (e.g. `swagger_parser`) via `tool/generate_api_client` scripts; commit the generated
   package; never edit it by hand. A `dev` diagnostics screen calls `GET /health/live`.
8. **Tests:** router guard unit tests (every account type × every tree); widget tests for the
   component states; golden tests for components and the three shells at 360, 768, 1024 and
   1440 dp, light and dark, text scale 1.0 and 2.0; accessibility guideline checks
   (`androidTapTargetGuideline`, `iOSTapTargetGuideline`, `labeledTapTargetGuideline`,
   `textContrastGuideline`).
9. **CI:** add a `flutter` job to `.github/workflows/ci.yml`: `flutter pub get`, `flutter gen-l10n`,
   `dart format --set-exit-if-changed .`, `flutter analyze`, `flutter test`, `flutter build web
   --dart-define-from-file=config/dev.json`, and a check that regenerating the API client changes
   nothing.
10. **Docs:** update `docs/07-directory-structure.md` (✅ marks), `docs/08-milestones.md` status,
    and `README.md` "What exists today".

## Must not

- Add any login, fake login or role picker. Add analytics, crash-reporting or advertising SDKs.
- Store anything in SharedPreferences or browser local storage except non-sensitive UI
  preferences (theme, last selected tab).
- Use colour or font-size literals outside `lib/core/design_system/`.

## Verify

```bash
cd apps/cimhans_care
flutter pub get && flutter gen-l10n
dart format --set-exit-if-changed . && flutter analyze && flutter test
flutter build web --dart-define-from-file=config/dev.json
dart run tool/check_branding.dart     # expected to FAIL until the logo files arrive (D1)
```

## Report

Use the `AGENTS.md` §7 format. Include the Flutter version, golden-test coverage (which screens,
sizes, themes), the branding check result, and the open item "application id and bundle
identifier to be confirmed by CIMHANS".
