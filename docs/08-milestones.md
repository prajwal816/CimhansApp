# 08 · Milestones, acceptance criteria and checkpoints

Scope summary: PRD §4. Detailed implementation briefs are in `milestone-briefs/`. A milestone is
**done** only when every acceptance criterion is verified by running the listed commands, the
documents are updated, and the work is committed. Screens that look right are not enough.

| Milestone | Status |
|---|---|
| M01-A Backend and database foundation | ✅ Done: verified locally on PGlite and in CI on PostgreSQL 17 (first run on GitHub: 51127988042, pre-M03 integration) |
| M01-B Flutter shell and design system | 🟡 Implemented; web verified locally and in CI. Android: the three flavors build in CI and the `dev` build ran on an Android phone (M03.5). iOS (debug, unsigned, no flavors) builds in CI but has not run on a device (B1); release builds wait for the logo files (D1) |
| M02 Authentication and accounts | 🟡 Implemented; backend and web app verified locally (PGlite, Auth emulator, browser check) and in CI (PostgreSQL 17, Auth emulator). Android: sign-in ran on a phone (M03.5). Open: iOS devices (as B1), step-up on endpoints of later milestones (C5), the open questions listed under M02; Firebase itself is decision D3 |
| M03 Dashboards | 🟡 Conditionally complete on branch `m03-role-dashboards`: verified locally (backend on PGlite, Flutter tests, browser check), in CI on PostgreSQL 17, and on an Android phone with the browser check in full on PostgreSQL 17 (M03.5, branch `m03-5-android-verification`). Open: an iOS device, the clinic's confirmation of the support details (D12, D15), review and merge; see the M03 section |
| M04 Clinic management | 🟡 Conditionally complete on branch `m04-clinic-management`: verified locally (backend on PGlite and PostgreSQL 17, the Auth emulator suite, Flutter tests, the browser check with all 14 flows on PostgreSQL 17), on an Android phone (the Galaxy A34, the final build included; TalkBack only in part) and in CI (pull request #8). Open: iOS, TalkBack's speech, the clinic's decisions D5, D8, D11, D12 (urgent help without a connection) and D15, review and merge; see the M04 section |
| M05 Appointments | ⏳ (D4, D5, D6) |
| M06 Therapy tasks and clinical records | ⏳ (D13) |
| M07 Communication, reports, privacy | ⏳ (D7, D10, D12) |
| M08 Billing and analytics | ⏳ (D14), not required for the first release |
| M09 Testing and security review | ⏳ independent reviewers needed |
| M10 Production deployment | ⏳ (D2, D9 final texts, professional sign-offs) |

## Definition of done (every milestone)

1. All acceptance criteria below verified by commands whose output was read, not assumed.
2. `npm run format:check && npm run lint && npm run typecheck && npm test` pass in `backend/`;
   `npm run openapi:check` passes; Flutter: `flutter analyze` and `flutter test` pass (from M01-B).
3. Every new endpoint has positive and negative authorisation tests (wrong account type, missing
   permission, no relationship → 404, unauthenticated → 401).
4. Every new database rule has a test for the allowed and the refused case.
5. Documents updated: PRD (if behaviour changed), `03`–`06` as affected, this file's status.
6. The report lists what is implemented, what is a placeholder or stub, and what was not verified.
7. Nothing is described as production-ready before M10's sign-offs.

## Git workflow

- `main` contains only verified work. Each milestone is built on a branch `mNN-<slug>`
  (M01-A: `m01-foundations`) and merged after its acceptance criteria pass and a person reviews it.
- Small commits, one logical step each, with a message saying what changed and why.
- After merging, tag the verified state: `mNN-verified` (e.g. `m01a-verified`).
- Never commit `.env` files, credentials, keys, database dumps or real data. CI must be green
  before merging once a remote exists.

---

## M01-A · Backend and database foundation ✅

Delivered: repository hygiene; planning documents; 9 SQL migrations (55 tables, rule triggers,
state machines, exclusion constraints, access catalogue); reference and synthetic seeds; NestJS
API skeleton (configuration validation, deny-by-default guard, problem+json errors, request ids,
security headers, no-store, redacted logs, health endpoints); OpenAPI export; Vitest test suite;
CI workflow; local PostgreSQL 17 compose file.

| # | Acceptance criterion | Verified by | Result |
|---|---|---|---|
| A1 | Migrations apply on an empty database; re-running applies nothing; edited applied files are refused | `sql-file-runner.spec.ts`, `schema.spec.ts`, `npm run db:setup:dev` twice | ✅ |
| A2 | Every rule in `03-database-schema.md` has an allowed and a refused test | `test/database/*.spec.ts` (80 tests) | ✅ |
| A3 | No overlapping active appointments for a therapist or a patient | `scheduling.spec.ts` | ✅ |
| A4 | Admin and parent roles can never hold clinical permissions; catalogue matches the API keys and `05-permissions.md` | `access-catalog.spec.ts`, `identity.spec.ts` | ✅ |
| A5 | Seeds: no invented durations or fees, nothing bookable; synthetic data refused in production | `seeds.spec.ts` | ✅ |
| A6 | Routes without an access policy are refused; non-public routes answer 401 until M02 | `test/e2e/http.spec.ts` | ✅ |
| A7 | Errors are problem+json without internal details; `no-store` and security headers everywhere | `test/e2e/http.spec.ts` | ✅ |
| A8 | Configuration refuses unsafe production settings and never prints values | `env.spec.ts` | ✅ |
| A9 | Contract committed and current | `npm run openapi:check` | ✅ |
| A10 | Lint, format, typecheck, build clean; coverage ≥ 80 % lines | `npm run lint`, `format:check`, `typecheck`, `build`, `test:cov` (86.8 % lines) | ✅ |
| A11 | The same tests pass on PostgreSQL 17 | CI job `backend-postgres` | ✅ (first GitHub run 51127988042, and every run since) |

## M01-B · Flutter shell and design system 🟡

Brief: [`milestone-briefs/m01b-flutter-shell.md`](milestone-briefs/m01b-flutter-shell.md).

Delivered: Flutter 3.50.3 app `apps/cimhans_care` (Android, iOS, web) with design tokens, light
and dark themes and components; the three role shells with adaptive navigation; router with the
account-type guard; `dev`-only design gallery and diagnostics screen; English ARB strings; the
generated API client `packages/cimhans_api`; Android product flavors; a web build that loads
nothing from third-party servers; golden, accessibility and rule tests; the branding check; CI
jobs. Not done yet: iOS builds in CI but has not run on a device (see B1). Android ran on a phone in
M03.5.

| # | Acceptance criterion | Verified by | Result |
|---|---|---|---|
| B1 | `apps/cimhans_care` builds for Android, iOS (on macOS) and web in three configurations, `dev`, `staging`, `prod`: values from `--dart-define-from-file=config/<env>.json` on every platform (web has no native flavors), plus Android/iOS flavors so the three can be installed side by side. | Web: `flutter build web` with `config/dev.json` and with `config/staging.json` (local). Android: flavors in `android/app/build.gradle.kts`, CI job `flutter-android`. iOS: CI job `flutter-ios` (without flavors) | 🟡 web ✅; Android ✅: the three flavors build in CI (debug APKs); the `dev` debug APK was built on Windows, installed and run on a Samsung Galaxy A34 with Android 16 (M03.5 report); iOS: builds in CI (debug, unsigned), flavors need Xcode on macOS |
| B2 | Design tokens and light/dark themes exactly as `06-ui-spec.md` §3–4; no colour or font-size literals outside `lib/core/design_system/`. | `components_test.dart` (themes, type scale, fonts of every component style), `contrast_test.dart`, `source_rules_test.dart` | ✅ |
| B3 | Three role shells with the navigation of `06-ui-spec.md` §5 and responsive layouts at 360, 768, 1024 and 1440 dp (golden tests, light and dark, text scale 1.0 and 2.0). | `shells_golden_test.dart` (48 images), `components_golden_test.dart` (8), `screens_golden_test.dart` (4), `adaptive_shell_scaffold_test.dart`, `accessibility_test.dart` (Flutter's tap-target, label and contrast guidelines) | ✅ goldens made on Windows; elsewhere they are rendered without pixel comparison |
| B4 | Router: `/parent`, `/therapist`, `/admin` trees; a guard sends any route of another account type to the user's own home (unit-tested); no role switcher exists anywhere. Until M02 the session is "signed out" and the shells are reachable only in widget tests and a `dev`-only design gallery that is excluded from `staging` and `prod` builds. | `redirect_test.dart`, `app_router_test.dart`, `source_rules_test.dart`; the staging web build contains none of the developer-tool code and answers `/#/dev/gallery` with "not found" (checked in Edge) | ✅ |
| B5 | `packages/cimhans_api` generated from `contracts/openapi.json`; the `dev` configuration calls `GET /health/live` and shows the result on a diagnostics screen. | `tool/generate_api_client.sh --check`, `diagnostics_page_test.dart`; dev web build in Edge against the local API: "The API is reachable (status: ok)", and with the API stopped "The API could not be reached." | ✅ |
| B6 | Logo: text placeholder in dev; a release (`prod`) build fails with a clear message if the official logo files are missing. No other logo artwork exists in the app. | `components_test.dart` (BrandLogo), `check_branding_test.dart`; `tool/build_release.sh web staging` and `tool/build_release.ps1 -Target web -Environment prod` stop with the D1 message (exit 1); the Flutter template's icons are replaced by plain black placeholders | ✅ release builds stay blocked until D1, by design |
| B7 | All strings in ARB files (en); `flutter gen-l10n` runs in CI. | `source_rules_test.dart`; `flutter gen-l10n` reproduces the committed files byte for byte; CI step | ✅ locally and in CI |
| B8 | CI job: `flutter analyze`, `flutter test`, `flutter build web --dart-define-from-file=config/dev.json`. | `.github/workflows/ci.yml` jobs `flutter`, `flutter-android`, `flutter-ios`; the same commands pass locally | ✅ (first GitHub run 51127988042) |

Open items found in M01-B (none blocks M02):

- The application id `com.example.cimhans_care` (and the iOS bundle identifier) is a placeholder:
  CIMHANS must confirm the id and the publisher accounts before the first store build; changing it
  later creates a different app.
- iOS flavors (schemes and build configurations for `dev`, `staging`, `prod`) need Xcode on macOS.
  Until then `NSAllowsLocalNetworking` is set for every iOS build; the app itself refuses
  non-HTTPS API addresses outside `dev`.
- No release signing keys exist (Android release builds use the debug key and must not be
  distributed); they are created in M10 and never committed.
- On a 360 dp phone the bar label "Appointments" is shrunk to fit (about 10 sp, about 9 sp at the
  largest text size) so that it is never cut or broken inside the word. CIMHANS may prefer a
  shorter word for the bar; page titles keep "Appointments".
- The web app downloads 3.1 MB of fonts on first load (full Noto Sans character sets). Subset them
  to the scripts CIMHANS needs before production (M09). Characters the bundled fonts lack (for
  example emoji, relevant for messages in M07) show a placeholder glyph on web, because font
  downloads from Google are turned off; bundle an emoji font if messages need one.

## M02 · Authentication and accounts 🟡

Brief: [`milestone-briefs/m02-authentication.md`](milestone-briefs/m02-authentication.md). Requirements AUTH-01…14, ADM-13.

Backend delivered (steps 1–9): Kysely query building with generated table types; units of work
and the audit service; Firebase ID token verification and the access pipeline (second factor for
staff, consent gate, step-up); account, consent, invitation, role and privacy-request endpoints;
rate limits; the bootstrap command; tests with the fake identity provider and against the
Firebase Auth emulator. Deviations from the plan: `04-api-spec.md` (marked **Changed**/**Added**)
and ADR-017…019.

Flutter delivered (steps 10–11): Firebase Authentication, on the web with the JS SDK served from
the app's own origin (ADR-016), and the Auth emulator in `dev`; a session built from `GET /me`
that decides every redirect (signed out, email not verified, registration, second factor,
consents, account problems, the shell for the account type); screens for welcome, sign-in,
sign-up, password reset, email verification, parent registration, invitation, second factor
(set-up and sign-in) and consents; Settings with sign out and sign out of all devices. Tests: the
session and the flows with a fake identity provider and a fake API, accessibility (light and
dark, 200 % text), goldens; `infrastructure/local/web-check` drives the web build in a browser
against the emulator and the local API.

| # | Acceptance criterion | Verified by | Result |
|---|---|---|---|
| C1 | Firebase ID tokens verified (signature, audience, issuer, expiry); user loaded from PostgreSQL each request (cached ≤ 60 s, invalidated on change); claims never used for roles. | `firebase-identity-provider.spec.ts`, `test/emulator`; no cache at all (ADR-018) | ✅ |
| C2 | Inactive users and tokens issued before `tokens_valid_after` get 401 on their next request. | `me.spec.ts`, `access.spec.ts`, `test/emulator`; compares the sign-in time `auth_time` (02-architecture §6) | ✅ |
| C3 | Parent registration and staff invitation acceptance use the `@IdentityTokenOnly()` policy and nothing else does (test enumerates routes). | `routes.spec.ts`, `contracts/access-policies.md` | ✅ |
| C4 | Staff without MFA can reach only enrolment endpoints. | `routes.spec.ts` (only `GET /me` and sign-out-everywhere; enrolment itself happens at Firebase), `test/emulator` | ✅ |
| C5 | Step-up (sign-in ≤ 5 min) enforced on role changes, audit export, staff deactivation. | `routes.spec.ts` pins the SU routes (role changes, invitations), `test/emulator` | 🟡 audit export and staff deactivation get it when they are built |
| C6 | Consent gate: pending consents block every endpoint except `/me*` and `/auth/*`. | `routes.spec.ts`, `me.spec.ts`, `test/emulator` | ✅ |
| C7 | Rate limits with 429 + `Retry-After`; stricter on `/auth/*`. | `rate-limit.spec.ts` | ✅ (per API instance, ADR-019) |
| C8 | Bootstrap CLI creates the first super admin and clinical director once, refuses afterwards, audited. | `bootstrap.spec.ts` (every guard checked by mutation), `test/emulator` | ✅ |
| C9 | Audit service writes `audit_logs` for every write and every denied patient-scoped request. | `test/database/audit.spec.ts` and the audit rows asserted in each endpoint's tests; `privacy-requests.spec.ts` for a denied patient | ✅ |
| C10 | Flutter: sign-in, registration, verification, MFA enrolment, invitation acceptance, consent review; after sign-in `GET /me` decides the shell; sign out and sign out everywhere. | `flutter test` (session, sign-in flows, accessibility, goldens); `infrastructure/local/web-check` on the web build against the emulator and the API (M02.5: parent, staff, parents' optional second factor, a real invitation accepted, consent review, password reset, API unreachable, deactivated account; only the app, the API and the emulator contacted) | 🟡 web ✅; Android on a phone (M03.5): sign-in, registration with email verification, the second factor (a parent's optional one, staff sign-in with a code), sign out and sign out everywhere; invitation acceptance, renewed consent and password reset on the web only; iOS builds in CI but has not run on a device (as B1) |
| C11 | Tests run against the Firebase Auth emulator in CI; no real Firebase project credentials in the repository. | `backend-auth-emulator` job; the same command passed locally (`infrastructure/local/firebase-emulator`: `npm run test:backend`) | ✅ (first GitHub run 51127988042) |

- The browser check found two faults that the tests with the fake identity provider cannot see.
  Setting up the text-message factor sent `"displayName": null`, which Firebase refuses (the
  factor now has a name). A browser that kept a sign-in had it checked with Firebase's real
  servers before the app connected to the emulator (a `dev` build now keeps the emulator's
  address: `apps/cimhans_care/config/README.md`).
- The second factor is a text message so far, required for staff and (since M02.5) optional for
  parents in Settings. AUTH-04 prefers an authenticator app (TOTP), which the Auth emulator
  refuses (probed in M02.5); it comes with the Firebase project (D3).
- **Open question (ADR-016):** outside the emulator, text-message codes on the web need Google
  reCAPTCHA, which loads from Google's servers, and App Check on the web (AUTH-12) needs
  reCAPTCHA Enterprise. Proposed answer and the approvals CIMHANS must give: ADR-020
  (`docs/decisions/ADR-020-web-second-factor-and-app-check.md`).
- Rate limits are counted per API instance (ADR-019): a shared store is needed before more than
  one instance runs.
- AUTH-13 (privacy requests "in Settings"): the endpoints exist and are tested. The app's
  screens came in the pre-M03 integration (M02.5 issue F-09): Settings → Privacy and data →
  Privacy requests, with the person's requests and a form for a new one
  (`lib/features/settings/privacy_requests.dart`, `test/features/settings/privacy_requests_test.dart`,
  web check `privacy`). No response time is promised and nothing is deleted automatically (D10);
  the clinic handles the requests from M07.

## M02.5 · Engineering verification ✅ (checkpoint, no new milestone scope)

An audit between M02 and M03: PostgreSQL 17 verification, Firebase and browser checks,
dependency review, corrections with regression tests, and the decision register. Findings,
evidence and the M03 recommendation: `docs/reports/M02_5_ENGINEERING_VERIFICATION_REPORT.md`.

## M03 · Dashboards 🟡

Brief: [`milestone-briefs/m03-dashboards.md`](milestone-briefs/m03-dashboards.md). Requirements: PAR-01, PAR-02, PAR-14, THR-01, ADM-01, AUTH-11.

Delivered on branch `m03-role-dashboards`. Backend: `GET /clinic` (public), announcements, and
one dashboard endpoint per account type (counts and the caller's own data only); reference
settings for the clinic's contact details (D15, unconfirmed) and the idle time; dev seed 0003 with
a second family and a trainee therapist. App: the first screen of each shell (parent home with a
child selector, therapist "Today", admin overview by permission with the week chart and its
table), the support screen, the staff idle lock, and the clinic clock. Deviations:
`04-api-spec.md` § M03.

| # | Acceptance criterion | Verified by | Result |
|---|---|---|---|
| D1 | `GET /clinic` (public) returns branch, hours, public services, urgent-help numbers and the messaging notice from settings. | `clinic.spec.ts` (from settings; services without durations or fees; changes followed; a malformed setting refused without revealing it; missing details empty or unconfirmed); web check `home` | ✅ |
| D2 | Parent, therapist and admin dashboard endpoints return only data the caller may see (tests with two families and two therapists). | `dashboards.spec.ts`: Parent One and Parent Three, the speech and the trainee therapist; another family's child answered `404` and audited; revoked links and clinical access; admin sections by permission (clinic admin, super admin, front desk); web check `home` (Parent One sees neither of Parent Three's children) | ✅ |
| D3 | Dashboard counts are activity counts; no percentages, scores or comparisons appear anywhere (test on response shapes). | `dashboards.spec.ts` (every key and number of the three responses); `parent_home_test.dart` (nothing on Home is a percentage, score or ranking) | ✅ |
| D4 | Admin overview has the weekly appointment chart with a table alternative; no patient names. | `admin_overview_test.dart`, goldens `dashboards/admin_week*`, web check `overview` (Monday to Sunday, the table, no child's name) | ✅ |
| D5 | Support screen and the emergency notice exactly as `06-ui-spec.md` §6.5. | `support_page_test.dart` (notice, urgent help and clinic from settings; unconfirmed details marked; the numbers reach screen readers); web check `home` | ✅ the support screen; the notice in every conversation comes with messaging (M07) |
| D6 | Staff web sessions lock after the configured idle time. | `idle_lock_test.dart` (staff only, the server's minutes, pointer and page-level activity, activity shared between the app's tabs, sign-out with a notice); web check `today` (an accessibility-tree action counts; activity told to and heard from another tab; signed out after the idle time) | ✅ (limits below) |

- Idle lock: a sign-out rather than a lock screen (`06-ui-spec.md` §6.5a). 30 minutes
  (`security.staff_idle_lock_minutes`) is a development value, not clinic policy. The app's tabs
  share activity, as they share the sign-in. Not done yet: a warning before the sign-out; the
  keyboard of a real phone was not tried.
- The browser check (`infrastructure/local/web-check`) found an accessibility fault that the
  widget tests had not: selectable text on the privacy request card and the support screen
  became a text field, which the web gives screen readers without its value, so the reference
  and the urgent-help numbers were not read. Fixed, with tests that fail on the old code.
- Android: sign-in, the three dashboards and the support screen ran on a Samsung Galaxy A34
  (Android 16) in M03.5. Two defects that only a phone shows are fixed there: a phone could not
  sign in (the Auth emulator address) and the back button closed the app from another
  destination. iOS: not run (no Mac). CI on the M03 branch (pull request #6) passes; the run
  numbers are in the M03 report.
- Clinic details (D15) are the supplied development reference, marked "Not yet confirmed by
  CIMHANS"; the PIN code is left empty while the two published codes disagree. Urgent-help
  numbers and the messaging notice wait for the clinic's approval (D12).
- Reports: `docs/reports/M03_INTEGRATION_AND_DASHBOARD_IMPLEMENTATION_REPORT.md` and
  `docs/reports/M03_5_PHYSICAL_ANDROID_VERIFICATION_REPORT.md`, verdict **M03 CONDITIONALLY
  COMPLETE — REMAINING ITEMS DOCUMENTED**. Remaining: an iOS device run, the clinic's
  confirmation of the support details and the idle time, and review and merge of pull requests
  #1–#7.

## M03.5 · Physical Android verification ✅ (checkpoint, no new milestone scope)

The development build on a physical Android phone over USB (`adb reverse`; nothing opened on the
network), against the local API and the Auth emulator: parent, therapist and clinic admin signed
in and their dashboards observed. The browser check ran in full on PostgreSQL 17 (real
invitation, renewed consent, deactivated account). Fixes with regression tests: sign-in on a
phone, the back button, and the development API, which listened on every network interface
and now listens on `127.0.0.1` by default (`LISTEN_ADDRESS`; staging and production unchanged).
A rule test for the Android network rules. How to test on a phone:
`docs/operations/android-device-testing.md`. Findings, evidence and the M04 entry criteria:
`docs/reports/M03_5_PHYSICAL_ANDROID_VERIFICATION_REPORT.md`.

## M04 · Clinic management 🟡 conditionally complete

Requirements: PAR-03/04/07/08, THR-02/03/12, ADM-02…05, 07, 13…15, COM-08.

| # | Acceptance criterion | Verified by | Result |
|---|---|---|---|
| E1 | Parents register children as prospective patients; details appear only after verification. | `children.spec.ts`; `parent_children_test.dart`; web check `family`; phone | ✅ |
| E2 | Guardian verification records method and note; flags restrict capabilities (tests per flag). | `guardian-links.spec.ts`, `children.spec.ts`, database tests; web check `family` (booking turned off, then the relationship revoked); phone (a verification, a refusal) | ✅ |
| E3 | Therapists see only assigned patients with approved clinical access; others → 404. | `therapist-patients.spec.ts` (ended assignment, revoked access, denial audited); web check `family`; phone (My Patients) | ✅ |
| E4 | Directory shows approved profiles only and never personal contact details. | `employees.spec.ts` (an allow-list of response keys) | ✅ |
| E5 | Allocation history kept; ending an assignment removes access immediately. | `assignments.spec.ts` (concurrent creates and transfers on PostgreSQL 17), database tests; web check `family`; phone (two allocations, an end) | ✅ |
| E6 | Services: durations, fees and booking flags edited only by `services.manage`; seeded values stay empty until CIMHANS sets them. | `services.spec.ts`, `seeds.spec.ts`; web check `clinic` (an unconfigured service cannot be made bookable); phone (the empty values, a save that kept them empty) | ✅ |
| E7 | Audit log viewer with search; each search audited; export requires step-up. | `audit-logs.spec.ts`, `csv.spec.ts`; web check `clinic` (the downloaded file: documented columns, no IP address, no formula cells); phone (a search) | ✅ |
| E8 | Admin screens never show clinical content (response-shape tests). | `admin-isolation.spec.ts` (every admin response scanned); web check `clinic` | ✅ |

"Phone" names what was also seen on the Galaxy A34 (report section Q).

- Built on `m03-5-android-verification` (`9247e9f`): migrations 0011 and 0012, 73 routes in five
  modules (no new permission or role), the parent, therapist and admin screens
  (`06-ui-spec.md` §6.7). Brief: `milestone-briefs/m04-clinic-management.md`.
- The browser check (`infrastructure/local/web-check`) and the review of its screenshots found
  ten defects the widget tests had not, among them lists that kept old data after a change, a heading that merged with a
  section's only control for screen readers, and an unpublished fee worded as if confirmed. All
  are fixed, with tests (report section S).
- Android: the M04 screens ran on the Galaxy A34 as a parent, a therapist and both kinds of
  admin, with landscape, larger text, dark mode, lock and unlock, background and foreground.
  The phone found seven more defects, all fixed with tests (S-17 to S-23):
  - text read before its heading;
  - back links;
  - staff wording;
  - a stale form;
  - a typed date read month first;
  - a date keyboard without the "/";
  - the allocation form asking for a patient it already had.

  The final build was checked on the phone, with creating an employee, saving a service, and
  loading and retry. TalkBack's speech could not be checked: TalkBack's own first run took over
  the phone. The order it reads was checked in the accessibility tree instead. iOS: not run (no
  Mac).
- Seen on the phone, not changed: without a connection, Support cannot show the urgent-help
  numbers. They are clinic settings that come through the API, and keeping them on the device is
  part of decision D12. It is an M03 page.
- Clinic decisions still open for M04's data: D5 (services, durations, fees, booking), D8
  (verification procedure), D11 (roles), D15 (clinic details). Nothing was invented to fill
  them. Security items awaiting decisions: `operations/security-backlog.md`.
- Report: `docs/reports/M04_CLINIC_MANAGEMENT_IMPLEMENTATION_REPORT.md`, verdict **M04
  CONDITIONALLY COMPLETE — REMAINING ITEMS DOCUMENTED**. Remaining: an iOS device, TalkBack's
  speech, the clinic's decisions, review and merge of pull requests #1–#7 and the M04 pull
  request.

## M05 · Appointments ⏳

Requirements: APT-01…12, PAR-06, THR-07, THR-11, ADM-06, ADM-09.

| # | Acceptance criterion |
|---|---|
| F1 | Slots respect availability, exceptions, holidays, branch hours and existing appointments in Asia/Kolkata (table-driven tests incl. day boundaries). |
| F2 | Concurrent bookings of one slot: exactly one succeeds, others get 409 `time_unavailable` (run on PostgreSQL in CI). |
| F3 | Holds expire via the worker job; the requester is notified (in-app until M07 delivery). |
| F4 | Cancellation and reschedule rules of D4 enforced on the server; reschedule is one transaction. |
| F5 | Services without a configured duration cannot be booked. |
| F6 | Idempotent booking: a retried request with the same key creates one appointment. |
| F7 | Worker runs as a separate process from the same codebase; jobs are idempotent. |

## M06 · Therapy tasks and clinical records ⏳

Requirements: TASK-01…10, PAR-05, THR-04…06, 09, 14, ADM-08.

| # | Acceptance criterion |
|---|---|
| G1 | Plans with goals, approval per supervision rule, revision history visible to therapists. |
| G2 | Tasks generate occurrences; parents submit (append-only); therapists give feedback (append-only). |
| G3 | Overdue job marks occurrences and sends one gentle reminder; late submissions accepted. |
| G4 | Clinical notes: draft, sign, amend; author-only by default; never visible to parents or admins. |
| G5 | Break-glass: director only, reason, time-boxed, every read audited, visible in the audit log. |
| G6 | File uploads through signed URLs, scanned before use, downloads only after authorisation. |
| G7 | Admin task view shows aggregates only, groups < 5 suppressed. |

## M07 · Communication, reports, privacy ⏳

Requirements: COM-01…08, PAR-09…11, THR-08, 10, 13, ADM-12, 16, AUTH-13.

| # | Acceptance criterion |
|---|---|
| H1 | Conversations follow the participant rules; a revoked guardian or ended assignment stops sending immediately. |
| H2 | Messages never edited or deleted; moderation hides with a reason (new `messages.moderate` permission). |
| H3 | Push text is always generic (database allow-list) and contains no ids of people; email contains no clinical content. |
| H4 | Reports: draft → approve → release → withdraw; parents see released reports only with `can_view_clinical_reports`. |
| H5 | Privacy requests processed with due dates; legal holds stop erasure; retention per D10. |
| H6 | Every conversation and the support screen show the emergency notice. |

## M08 · Billing and analytics ⏳

Requirements: BIL-01…06, PAR-12, ADM-10, ADM-11.

| # | Acceptance criterion |
|---|---|
| I1 | Billing migrations with integer paise, invoice statuses, payments and refunds; append-only payment records. |
| I2 | Online payment code path disabled by configuration until D14; no gateway keys in the repository. |
| I3 | Sample billing data is synthetic and small; no figures from public company research. |
| I4 | Analytics suppress groups < 5 and never show clinical content. |

## M09 · Testing and security review ⏳

| # | Acceptance criterion |
|---|---|
| J1 | Permission test matrix: every endpoint × every role × relationship case. |
| J2 | OWASP ASVS Level 2 self-assessment documented; findings fixed or accepted by CIMHANS. |
| J3 | Independent penetration test of staging; findings fixed and retested. |
| J4 | Accessibility audit (WCAG 2.2 AA) of the key flows on Android, iOS and web. |
| J5 | Load test meets the NFR targets on staging. |
| J6 | Upgrade review (NestJS 12, TypeScript 7, dependencies) per ADR-009. |
| J7 | Professional review of privacy obligations, clinical workflows and security controls requested and its findings tracked. |

## M10 · Production deployment ⏳

| # | Acceptance criterion |
|---|---|
| K1 | Infrastructure as code for staging and production in the approved region (D2); no manual console changes. |
| K2 | Least-privilege database roles (no TRUNCATE/ALTER/DROP for the app); secrets only in Secret Manager. |
| K3 | Backups with point-in-time recovery; a restore drill meets RPO ≤ 15 min and RTO ≤ 4 h. |
| K4 | Monitoring and alerts for errors, latency, job failures and denied-access spikes. |
| K5 | Final legal texts (D9) published; placeholder consent documents cannot be published in production. |
| K6 | Store listings and privacy labels reviewed by CIMHANS. |
| K7 | Go-live checklist signed by CIMHANS, including the professional reviews of M09. Only then may anyone call the system production-ready. |
