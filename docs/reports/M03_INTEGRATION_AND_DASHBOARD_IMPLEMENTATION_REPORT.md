# CIMHANS Care: pre-M03 integration, Android deployment and M03 dashboards

**Date:** 23 December 2026. **Branches:** `pre-m03-integration` (pull request #5) and
`m03-role-dashboards` (pull request #6), stacked on the earlier milestone branches. Nothing is
merged into `main`.

**Status:** development only, **not production-ready**. All data is synthetic; the clinic's
contact details are the development reference CIMHANS supplied and are marked unconfirmed.
Professional review (privacy, clinical, security) is still required before any production use
(M09/M10).

**In short:**
- **GitHub:** the repository is on GitHub and backed up.
- **CI:** passes on PostgreSQL 17, including a new check of what the database server logs.
- **Privacy requests:** the AUTH-13 screens exist.
- **Decisions:** their status is recorded.
- **M03:** the three role dashboards, the support screen and the staff idle lock are built and
  verified on the web and in CI.
- **Not done:** Android has not run on the phone. This machine has no Android SDK and no phone
  was connected; the steps for you are in section D.
- **Verdict (section K):** M03 CONDITIONALLY COMPLETE.

---

## A. GitHub integration and backup

| Item | State |
|---|---|
| Remote | `origin` = `https://github.com/prajwal816/CimhansApp.git` (public, as authorised); no credentials in the URL; pushes authenticate through Git Credential Manager |
| Before the first push | Tracked files and all history were scanned for private keys, Google API keys, GitHub/AWS/Slack/Stripe tokens and service-account files: no hits. With the owner's approval, the author email of every commit was changed to GitHub's no-reply address; content and dates are unchanged. The old refs (`refs/original/*`) stay on this machine only and were never pushed. |
| Clean-ups before publishing | The archived prototype listed the clinic's two founders with short biographies from the clinic's public website. They are now "Sample Founder" and "Sample Co-founder" (`793e3c3`); earlier history is unchanged by the owner's decision. The vendored Firebase JS SDK now ships its Apache-2.0 licence (`b8e5c92`). |
| Pushed, by name | `main`, `m01-foundations`, `m01b-flutter-shell`, `m02-authentication`, `m02-5-engineering-verification`, `pre-m03-integration`, `m03-role-dashboards`. No force push, mirror push or tags; no branch merged; visibility not changed. |
| Checks before each push | The outgoing commits were scanned for secret patterns, email addresses other than `@example.com` and the no-reply addresses, and the owner's private addresses. The only hits: the clinic's published business number (D15, supplied for development) and an obviously fake test number (`+91 00000 12345`). |
| Pull requests (stacked) | #1 `m01-foundations` → `main`; #2 `m01b-flutter-shell` → #1; #3 `m02-authentication` → #2; #4 `m02-5-engineering-verification` → #3; #5 `pre-m03-integration` → #4; #6 `m03-role-dashboards` → #5 |
| Backups (outside the repository) | In the folder `Company-Cimhans-backups` beside the repository: `cimhans-pre-m03.bundle` (22 Dec) and `cimhans-m03-2026-12-23.bundle` (all refs, checked with `git bundle verify`), and a copy of `response.md` |
| Left alone | `response.md` (untracked, by the owner's choice); `cimhans-postgres` and `cimhans-redis` (Docker was not started at all) |

**Recommendation:** the repository is public and holds only synthetic data and the clinic's
public contact details. Before any real configuration, credentials or data exist, move it to a
private repository in an organisation account that CIMHANS controls. Protect `main` with the CI
jobs as required checks (the M02.5 report, section B, has the proposal).

**Merge order:** #1 → #2 → #3 → #4 → #5 → #6, each with "Create a merge commit". Squash or rebase
would give the commits new hashes, and the reports quote them. After each merge, set the next pull
request's base to `main`. Nothing is merged automatically.

## B. CI verification and fixes

The workflow `.github/workflows/ci.yml` runs on pull requests and on pushes to `main`. Its jobs:
- backend on PGlite: format, lint, types, build, contract, tests with coverage;
- backend on PostgreSQL 17;
- backend with real ID tokens from the Firebase Auth emulator, on PostgreSQL 17;
- **new:** PostgreSQL 17 logging check (section G);
- Flutter: l10n, API client, format, analyze, tests, web builds;
- Android debug APKs of the three flavors;
- iOS debug build without signing.

| Run | Branch, commit | Result |
|---|---|---|
| 51127988042 | `pre-m03-integration` `6ddd455` | 6 of 6 jobs passed |
| 51241056769 | `m03-role-dashboards` `23e7b14` | 6 of 6 passed |
| 51242064567 | `12eed6c` | the new logging check found one case different from what was expected (section G); the next push cancelled the rest of the run |
| 51242675645 | `64daad6` | 7 of 7 passed, logging check included |
| 51243968193 | `5034a0d` (last commit) | 7 of 7 passed |

Fixes:
- `backend/test/e2e/announcements.spec.ts` had been committed without Prettier formatting
  (`9bbc63f`), so `format:check` would have failed. Fixed in `2c19d8d`.
- Gradle downloads are cached in the Android job (`c6d55c3`, pre-M03).
- Connection logging in the logging check had to be a server setting (`2e422bd`, section G).

Golden images are compared on Windows only (ADR-015); the Linux CI run executes those tests
without comparing pixels.

## C. Android environment verification

Checked on 23 December 2026, read-only:

| Item | Found |
|---|---|
| Flutter | 3.50.3, installed in the user's profile (not upgraded) |
| Android SDK | **missing**: no `%LOCALAPPDATA%\Android\Sdk`; `ANDROID_HOME` and `ANDROID_SDK_ROOT` unset |
| Platform-Tools | installed by winget (`adb` 1.0.41) but not on the PATH; `adb devices`: **no device attached** |
| NDK r30 | Unpacked in the Downloads folder, beside its zip: left untouched and unused. The project uses Flutter's default NDK `28.2.13676358`, not r30. |
| Project | compileSdk and targetSdk 36, minSdk 24, NDK 28.2.13676358 (Flutter 3.50.3's defaults); flavors `dev`, `staging`, `prod`; placeholder application id `com.example.cimhans_care` (`.dev` for the dev flavor). The dev flavor allows plain HTTP only to `localhost`, `127.0.0.1` and `10.0.2.2`; staging and prod allow HTTPS only. |
| Builds | CI builds debug APKs of all three flavors on every pull request, so the Gradle setup compiles. No build has been installed on a device. |

Nothing was installed, no licence was accepted, no environment variable was set, and no other
Android project was touched.

## D. Build, installation and run on the Galaxy A34: not done

Blocked: there is no Android SDK on this machine and the phone was not connected. These steps
need you. When steps 1–3 are done, I can do the rest and leave the app installed.

1. Install Android Studio and open its SDK Manager. Under SDK Platforms install **Android SDK
   Platform 36**. Under SDK Tools install **Android SDK Build-Tools 36.0.0**, **NDK (Side by
   side) 28.2.13676358**, **Android SDK Command-line Tools (latest)** and **Android SDK
   Platform-Tools**. The default location `%LOCALAPPDATA%\Android\Sdk` is fine. Leave NDK r30 in
   Downloads as it is.
2. In a terminal, run `flutter doctor --android-licenses` and read and accept the licences
   yourself. `flutter doctor -v` should then show the Android toolchain without errors.
3. On the phone, open Settings → About phone → Software information and tap **Build number**
   seven times. Then turn on Settings → Developer options → **USB debugging**. Connect the phone
   by USB and allow this computer's RSA key when the phone asks. `adb devices` must list the
   phone as `device`.
4. On the computer, start the Auth emulator (`infrastructure/local/firebase-emulator`:
   `npm start`) and the API (`backend`: `npm run start:dev`, with `.env` as in `.env.example`;
   run `npm run db:setup:dev` first if `backend/.local/pgdata` does not exist).
5. Forward the phone's local ports to the computer over USB; nothing is exposed on the network.
   `10.0.2.2` works only in the Android emulator, not on a phone.
   `adb reverse tcp:3000 tcp:3000` and `adb reverse tcp:9099 tcp:9099`.
6. In `apps/cimhans_care`, run
   `flutter run --flavor dev --dart-define-from-file=config/dev.json -d <device id>`. This
   installs the debug build as its own app, `com.example.cimhans_care.dev`, beside anything
   else on the phone. APK files are never committed.
7. Sign in with synthetic accounts only. Create a parent account with an `@example.com` address
   (the verification link appears in the emulator's terminal output and at
   `http://127.0.0.1:9099/emulator/v1/projects/demo-cimhans-care/oobCodes`). Or run one
   browser-check flow first, which gives the seeded synthetic people an emulator sign-in
   (`infrastructure/local/web-check/README.md`, "What it changes"). No real phone number is
   needed: the emulator lists text-message codes at
   `http://127.0.0.1:9099/emulator/v1/projects/demo-cimhans-care/verificationCodes` instead of
   sending them. Staff sign-in with a code on Android has not been tried yet.

## E. AUTH-13: privacy requests in the app

Built in the pre-M03 integration (`b39d38f` app, `7a6e57f` browser check, `6ddd455` docs):
- **Where:** Settings → Privacy and data → **Privacy requests**, for every account with
  `privacy.submit_own`.
- **The list:** the person's own requests, newest first. Each shows its kind, status, the dates
  it was sent and closed (Asia/Kolkata), their own text and the reference, with earlier
  requests page by page.
- **The form:** the five kinds of AUTH-13 and optional details of at most 4,000 characters, with
  the advice to leave out health details. Asking for deletion is confirmed in a dialog, and
  nothing is deleted then.
- **Handling notice:** marked NOT LEGAL TEXT. It says the clinic has not yet confirmed how it
  handles requests, so no response time is promised (D10).

In M03 the browser check found an accessibility fault (`7f61d1d`). The reference was selectable
text, so each request card became one read-only text field. Flutter's web engine gives screen
readers a text field's label but never its value, so the reference was not read at all; the
support screen's urgent-help numbers had the same fault. Each line of a card is now read on its
own. A **Copy reference** button replaces the selection; it says "Reference copied" only after
the device accepted it. Tests that fail on the old code, and the `privacy` browser flow, cover it.

## F. Decisions (Phase F)

Nothing here is decided by this report. Each decision lists what the app does meanwhile.
Defaults: `docs/00-plan-review.md` §5 (D12 and D15 were updated to what is built).

| # | Decision | What the app does meanwhile | Needed from CIMHANS | Needed by |
|---|---|---|---|---|
| D1 | Official logo files | Builds show the text "CIMHANS Care", no substitute graphic. `dart run tool/check_branding.dart` fails as intended, listing six missing files. Release builds stop at that check. Monochrome palette kept (#000000, #171717, #F5F5F5, #FFFFFF). | `cimhans-logo.svg`, `cimhans-logo-1024.png` (1024 px wide, transparent), `cimhans-symbol.svg`, `cimhans-symbol-1024.png` (1024 × 1024), white on transparent, into `assets/branding/`. The two PNGs are also copied unchanged into `apps/cimhans_care/assets/branding/`. Steps: `assets/branding/README.md`. | Before any release (asked for since M01-B) |
| D2 | Hosting and region | Nothing deployed. Proposal: Google Cloud `asia-south1`, Cloud SQL for PostgreSQL 17. There, section G's logging settings would be Cloud SQL database flags. | Approval, with a privacy adviser (data location) | Staging by M05; M10 |
| D3 | Authentication provider | Development uses the Auth emulator only (demo project, no credentials). No production Firebase project exists. | Approval and a Firebase/Identity Platform project; ADR-020's approvals | M02 (development uses the default) |
| D9 | Consent and legal texts | Placeholders marked NOT LEGAL TEXT | Legal drafting and translation | Drafts since M02; final by M10 |
| D10 | Retention and deletion | Privacy requests are recorded. Nothing is deleted automatically and no response time is promised. | Retention periods, deletion procedure, response time | M07 |
| D12 | Messaging policy | The notice ("Messages are answered during clinic hours. This app is not monitored for emergencies.") and the urgent-help numbers (112; Tele-MANAS 14416) are settings. They show as "Not yet confirmed by CIMHANS" and no response time is promised. Messaging itself is M07. | Approve the notice and the numbers, or replace them | M03 texts; M07 |
| D14 | Payments | Disabled; nothing built | Provider and GST treatment (with the clinic's CA) | M08 |
| D15 | Clinic information | The supplied details are held centrally (`clinic.*` settings, branch row, opening hours) and shown as "Not yet confirmed by CIMHANS". The PIN code is left empty: the registered office has 500072, the public listing 500085, and neither is chosen silently. Opening hours are never used as consultation availability. | Confirm the address with its PIN code and the hours | M04 |
| — | Staff idle time | 30 minutes (`security.staff_idle_lock_minutes`), a **development value**, not clinic policy. Staff on the web are signed out after it; parents and the phone apps are not. | The clinic's policy, ideally with the security review | Before production (M09 review) |
| ADR-020 | Second factor and App Check on the web | **Proposed.** Outside the emulator, text-message codes on the web need reCAPTCHA from Google's servers, and App Check needs reCAPTCHA Enterprise. Both conflict with ADR-016 unless approved. Proposed answer: an authenticator app (TOTP) for staff, text messages only where CIMHANS accepts reCAPTCHA, App Check on the phone apps first. | The approvals listed in `docs/decisions/ADR-020-web-second-factor-and-app-check.md` | With D3 |

Tracked dependencies (§9.5); none was introduced as a real service:

| Dependency | State | Owner, when |
|---|---|---|
| Approved privacy documents | Placeholders (D9, D10) | CIMHANS and legal, M10 |
| Production authentication configuration | None; emulator only (D3) | CIMHANS: a staging project by M05, production by M10 |
| Authenticator app (TOTP) | Not possible in the emulator (probed in M02.5); needs a real project (ADR-020) | With D3 |
| App Check | Not enabled (ADR-020) | With D3 |
| External-service privacy review | Firebase, Google Cloud and any SMS provider; not done | Privacy adviser, M09/M10 |
| Production hosting | None (D2) | CIMHANS, M10 |
| Payment integration | Disabled (D14) | CIMHANS, M08 |
| Professional security review | Not done | Independent reviewers, M09 |
| Final branding approval | Logo files missing (D1) | CIMHANS, before release |

## G. PostgreSQL logging and privacy review (Phase G)

Document: [`docs/operations/postgresql-logging.md`](../operations/postgresql-logging.md),
sourced from the PostgreSQL 17 documentation.

- **Where values can reach the server log:**
  - DETAIL lines of errors (key values, whole failing rows);
  - error messages themselves (unreadable input);
  - STATEMENT lines of failing statements (on by default);
  - statement and duration logging (bind parameters in full by default, when turned on);
  - role passwords in logged statements.
- **What the application already does:**
  - parameterised SQL only, and input validated before SQL;
  - database errors mapped to fixed messages, never shown to callers;
  - an error log with ids only, plus `redact()` as a last line of defence;
  - connections named (`cimhans-care-api` and others);
  - the audit trail in the database, not the server log.
  - Every `raise` in the migrations was reviewed (0001–0008; 0009 and 0010 have none): they
    interpolate ids, statuses, keys, codes and table names only.
- **Recommended for production:**
  - `log_error_verbosity = terse`;
  - `log_min_error_statement = panic`;
  - `log_statement = none` (`ddl` would log role passwords);
  - `log_parameter_max_length = 0`, and `log_parameter_max_length_on_error = 0`;
  - connection logging on, for the server;
  - `log_line_prefix` with user, database, application and SQLSTATE;
  - `pg_stat_statements` (normalised) instead of slow-statement logging.
  - Development and CI keep PostgreSQL's defaults, since all their data is synthetic.
- **No setting covers everything:** a value PostgreSQL cannot read as the requested type
  appears in the error message itself. The controls for that are input validation, restricted
  log access and short retention.

**Verification with synthetic values.** `infrastructure/local/postgres-logging/check-logging.mjs`,
in CI job `postgres-logging`, runs on a throwaway `postgres:17-alpine` container. It ran with
PostgreSQL's defaults (as read from the server) and with the recommended settings. Run 51242675645
gave **14 of 14 cases as expected**:

| Case | Defaults | Recommended |
|---|---|---|
| duplicate key | value logged | not logged |
| check constraint (whole row) | logged | not logged |
| literal in a failing statement | logged | not logged |
| unreadable cast | logged | **still logged** |
| duration logging | parameters logged | not logged |
| role password with `log_statement = ddl` | logged | **still logged** with `ddl` |
| connection | not logged (off) | logged: `connection authorized: user=postgres database=postgres application_name=…`, no values |

The first run (51242064567) found the one difference. A session that asks for `log_connections`
at start (`-c log_connections=on`) does not have its own connection logged, so the setting
belongs in the server configuration. The check now sets it for the server for a moment.

Not done: no production database exists, so no production setting was applied. Still open: log
access and retention (a CIMHANS decision), Error Reporting scrubbing, and professional review.

## H. Pre-M03 readiness checkpoint

| Requirement | State |
|---|---|
| Foundation verified on the production database version | ✅ CI on PostgreSQL 17, and with the Auth emulator |
| Authentication, consent, invitation, session and account flows | ✅ tests and the browser check (M02, M02.5) |
| Privacy requests reachable in the app (AUTH-13) | ✅ section E |
| Decisions tracked with safe defaults | ✅ section F |
| Logging reviewed | ✅ section G |
| Not blocking, per §11 | missing logo; production Firebase; consent wording; macOS; app store; payments; hosting; the disconnected phone (web development possible) |

Decision: the foundation was suitable, and M03 proceeded in the same assignment.

## I. M03 implementation

Commits on `m03-role-dashboards`, in order:
- `c4abd97` database: contact details and settings, synthetic data;
- `9bbc63f` API;
- `76afe23` client;
- `2c19d8d` week chart Monday to Sunday;
- `7f61d1d` app;
- `933e9b4` tests;
- `546e61a` goldens;
- `09dfd87` browser check;
- `23e7b14` docs;
- `12eed6c`, `2e422bd` logging check;
- `64daad6` logging and decision docs;
- `5034a0d` idle lock across tabs;
- this report.

**API.**
- `GET /clinic` (public): the clinic's details, services without durations or fees, opening
  hours, urgent-help numbers and the messaging notice, all from settings, with flags saying
  whether CIMHANS has confirmed them.
- `GET /announcements` (signed-in accounts): published announcements for the caller's
  audience and branch.
- `GET /parent/dashboard?patientId=` (`children.view_own`): one of the caller's verified
  children at a time. Another family's child is answered `404`, and the refusal is audited.
- `GET /therapist/dashboard` (`patients.view_assigned`): only patients the therapist is
  assigned to, with approved clinical access.
- `GET /admin/dashboard` (admin accounts only; others get `403`): each section appears only
  with its own permission (`patients.view_admin`, `employees.manage`,
  `appointments.manage_all`, `tasks.view_aggregates`, one for each queue), so no administrator
  is assumed to hold every permission. Counts only.
- Contract and generated client regenerated. Permissions come from the database through
  `GET /me`, never from Firebase token claims.

**App.**
- **Shells:** routing by the account type and permissions from `GET /me`; no role switching.
- **Parent home:** a greeting and the selected child only, with a child selector when there
  are several. Then the next appointment, activities due today, this week's activity counts,
  recent feedback, the care team and clinic announcements. A child whose relationship is not
  yet verified is named with a notice, never with details. Empty states when there is no
  verified child, no appointment or no care team yet.
- **Therapist "Today":** today's appointments; counts of assigned patients, active home
  activities and submissions awaiting review; the next seven days; recent activity. While
  clinical access is pending, the screen says so and shows nothing clinical.
- **Admin overview:** patients (registered, active, prospective), employees (active, on leave,
  therapists with clinical access), today's and this week's appointments, home-activity counts,
  the queues that need attention, and a Monday-to-Sunday chart with a table view. Counts only;
  no names.
- **Support** (parent "More"): the notice, the urgent-help numbers and the clinic's details,
  each unconfirmed part marked.
- **Staff idle lock:** a sign-out after the server's idle time, counting activity in every tab
  of the app.
- **Clinic clock:** Asia/Kolkata.
- **Shared components:** page, header with refresh, sections, the two-column layout, count
  tiles, item lists, notes, the error state with retry, announcements, and the week chart with
  its table; status chips come from the design system. Role logic stays outside them, and every
  string is in the ARB file.

**Design** follows `06-ui-spec.md`:
- monochrome tokens only;
- no gradients, decoration or cards in cards;
- counts are never shown as progress or percentages, and no child is compared or ranked;
- missing features (booking, submissions, messaging) appear as plain empty states, never as
  buttons that do nothing.

| # | Acceptance criterion | Result |
|---|---|---|
| D1 | `GET /clinic` from settings | ✅ |
| D2 | Dashboards return only what the caller may see (two families, two therapists) | ✅ |
| D3 | Counts only; no percentages, scores or comparisons (response shapes) | ✅ |
| D4 | Weekly chart with a table alternative; no patient names | ✅ |
| D5 | Support screen and emergency notice as `06-ui-spec.md` §6.5 | ✅ the screen; the notice in each conversation comes with messaging (M07) |
| D6 | Staff web sessions lock after the configured idle time | ✅ (no warning before the sign-out yet) |

Evidence for each criterion: `docs/08-milestones.md`, section M03.

**Not built (later milestones):** child registration and relationship management, patient
search and directories (M04); booking (M05); task submission and review (M06); messaging and
the notice in every conversation (M07); billing (M08).

**Known limits:**
- **Idle lock:** no warning before the sign-out; typing on a real phone's keyboard not tried.
- **Child selector:** its chips are announced as checkboxes on the web (how Flutter exposes
  choice chips there).
- **1024 px:** with the extended navigation rail the content is 719 dp wide, 1 dp under the
  720 dp that two columns need, so the three screens stay one column there. Wider windows get
  two columns.
- **Support contacts:** no tap-to-call or copy buttons yet.
- **Browser check:** ran in Chrome only (headless, with a phone user agent); Firefox and
  Safari were not tried.

## J. Testing and verification

| What | Command | Result |
|---|---|---|
| Backend checks | `npm run format:check`, `lint`, `typecheck`, `openapi:check` (local and CI) | ✅ |
| Backend tests | `npm run test:cov` (CI runs 51242675645 and 51243968193, the same numbers) | 30 files passed, 2 skipped (emulator suites, run in their own job); 261 tests passed, 14 skipped; lines 94.22 %, statements 94.11 %, branches 86.32 %, functions 94.95 % |
| Backend on PostgreSQL 17 | CI `backend-postgres` | ✅ |
| Backend with real emulator tokens | CI `backend-auth-emulator` | ✅ |
| Dashboard, clinic and announcement API after the last change | `vitest run test/e2e/dashboards.spec.ts test/e2e/announcements.spec.ts test/e2e/clinic.spec.ts` | 25 passed |
| API client | `tool/generate_api_client.sh --check` | up to date |
| Flutter | `dart format --set-exit-if-changed .`; `flutter analyze`; `flutter test --concurrency=2` (Windows; goldens compared) | 99 files unchanged; no issues; **528 passed** (CI run 51243968193: 528 passed) |
| Web build | `flutter build web --dart-define-from-file=config/dev.json --no-web-resources-cdn` | ✅; Wasm dry run succeeded |
| Android, iOS | CI builds | ✅ build only; not run on a device |
| Browser check | `node infrastructure/local/web-check/web-check.mjs` (Auth emulator, API on PGlite, dev web build) | Final run at `5034a0d`: passed parent, staff, security, password, offline, home, today, overview and privacy; passed in part: invitation; skipped: consent, account; **failed: none**. The skipped parts need the API on PostgreSQL (`WEB_CHECK_DATABASE_URL`; Docker was not started): accepting a real invitation, a deactivated account, and accepting the documents again with the same account. Consent passed in the first full run on the same database, which also found the fault of section E. |
| Logging check | CI `postgres-logging` | 14 of 14 as expected |
| Branding | `dart run tool/check_branding.dart` | fails as intended: six logo files missing (D1) |

Several new tests were checked against the faults they guard against: with the fix reverted, each
fails.
- **Count tiles:** unequal heights in a row.
- **Headings:** merged with their neighbours (the web turned them into landmarks).
- **Request card and support rows:** exposed as text fields without their values.
- **Idle lock:** another tab's activity ignored, or activity shared without the 10-second limit.

Not verified: Android and iOS devices; a real phone's keyboard with the idle lock; browsers
other than Chrome.

## K. Verdict

**M03 CONDITIONALLY COMPLETE**

All six M03 acceptance criteria are verified by tests, by the browser check on the web build and
in CI on PostgreSQL 17. The conditions:

1. **Devices:** run on the Galaxy A34 (and an iOS device) once the Android SDK is installed and
   the phone connected (section D). The apps build in CI but have not run on a device.
2. **Clinic confirmation:** the support details are development values until CIMHANS confirms
   them: the clinic address and PIN code (D15), the urgent-help numbers and the notice (D12),
   and the staff idle time.
3. **Review and merge:** pull requests #1–#6 in order, after review.

None of this is production readiness: section F lists what production still needs.

## L. Plan for M04 (clinic management). Not started.

Scope (`docs/08-milestones.md`, M04): E1–E8. That covers registering children as prospective
patients, guardian verification with flags, therapists seeing assigned patients only, the
directory without personal contact details, allocation history, service settings, the audit log
viewer, and admin screens without clinical content. Requirements: PAR-03/04/07/08, THR-02/03/12,
ADM-02…05, 07, 13…15, COM-08.

1. **Before starting:**
   - review and merge #1–#6;
   - write `docs/milestone-briefs/m04-clinic-management.md`;
   - ask CIMHANS for D8 (guardian verification procedure), D11 (staff roles) and D15 (address).
     D5 (service durations and fees) is needed for E6's values, not for its screens.
2. **Database:** most tables exist (migrations 0003–0004). Add new migrations only for gaps the
   brief finds (for example search indexes and directory approval fields), each rule with an
   allowed and a refused test.
3. **API, in order:**
   - child registration and the parent's own children;
   - guardian verification (verify, reject, revoke, flags) with step-up where required;
   - patients and allocation (assign, transfer, end; history kept; access removed at once);
   - employees and the directory (approved profiles only, no personal contacts);
   - services (`services.manage`; values stay empty until CIMHANS sets them);
   - the audit log search, where each search is audited and export needs step-up.
   - Each endpoint gets 401/403/404 and relationship tests, contract updates and an updated
     access-policy list.
4. **App:**
   - the parent's child registration and status;
   - admin screens for patients, guardians, employees, allocation, services and the audit log;
   - the therapist's patient list;
   - the directory.
   - These replace M03's empty states where they lead somewhere, and get widget, accessibility
     and golden tests.
5. **Verification:**
   - browser-check flows for registration, verification and allocation;
   - the Android device run (B1), if the SDK and phone are ready;
   - response-shape tests that admin screens carry no clinical content (E8).
6. **Carry over from M03:**
   - a warning before the idle sign-out;
   - tap-to-call and copy for the support contacts, if CIMHANS wants them;
   - two columns at 1024 px as well (a slightly lower threshold), if reviewers want it.

Risks: guardian verification without the clinic's procedure (D8) can only follow the documented
default. Directory content needs CIMHANS's approved profiles; until then it stays empty, never
invented.
