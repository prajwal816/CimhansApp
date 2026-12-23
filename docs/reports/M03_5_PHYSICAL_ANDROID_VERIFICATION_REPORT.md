# CIMHANS Care: M03.5 physical Android verification and M03 closure

**Date:** 23–24 December 2026. **Branch:** `m03-5-android-verification` (pull request #7),
stacked on `m03-role-dashboards` (#6). Nothing is merged into `main`.

**Status:** development only, **not production-ready**. All data is synthetic. Every account
lives in the Firebase Auth emulator on the development computer, and nothing was sent to a real
Firebase project, phone number or email address. Professional review (privacy, clinical,
security) is still required before any production use (M09/M10).

**In short:**
- The `dev` build ran on a physical **Samsung Galaxy A34 (Android 16)** over USB, against the
  local API and Auth emulator. A parent, a therapist and a clinic admin each signed in, and their
  dashboards were observed on the phone (sections H–K).
- **Defects fixed**, each with a regression test:
  - a phone could not sign in at all (D-1);
  - Android's back button closed the app from another tab's first screen (D-2);
  - the development API listened on every network interface, so other devices on the same
    network could reach it (D-4).
- **Browser gaps closed:** on PostgreSQL 17, all 12 browser-check flows passed and none was
  skipped. These include a real invitation, renewed consent and a deactivated account
  (section L).
- **Verdict (section A):** M03 CONDITIONALLY COMPLETE. The remaining items are documented, and
  none of them blocks M04 engineering (section S).

Status words used below: **Verified** (observed or tested), **Partially verified**,
**Implemented, not verified**, **Failed**, **Blocked**, **Placeholder**, **Deferred**.

---

## A. Executive summary

| Area | Result |
|---|---|
| Android toolchain on Windows (SDK 36, NDK 28.2, Java 25, Gradle 9.5) | Verified, no project change needed (D) |
| Debug APK of the `dev` flavor: build, install, start | Verified (F) |
| Phone ↔ API and Auth emulator over USB (`adb reverse`), nothing opened on the network | Verified after fixing D-1 and D-4 (G) |
| Parent: home, two children, support, settings, privacy requests, optional second step, registration | Verified on the phone (H) |
| Therapist: sign-in with a code, "Today", own patient only | Verified on the phone (I) |
| Clinic admin: sign-in with a code, overview, chart and table, no child names | Verified on the phone (J) |
| Session restore, sign out, sign out everywhere, back button, keyboard, network loss | Verified on the phone (K); D-2 fixed |
| Browser check on PostgreSQL 17 (invitation, consent, deactivated account included) | Verified: 12 of 12 flows passed (L) |
| iOS device | Blocked: needs a Mac (Q) |
| Clinic confirmations (D12, D15, idle time) | Open: CIMHANS (P) |
| Review and merge of pull requests #1–#7 | Open: owner (O) |

**Verdict: M03 CONDITIONALLY COMPLETE — REMAINING ITEMS DOCUMENTED**

All six M03 acceptance criteria (D1–D6) were already verified in tests, in the browser and in CI.
Two things are new in M03.5:
- the dashboards and sign-in have now run on a physical Android phone;
- the browser check has run in full on PostgreSQL 17.

The conditions that remain:
1. an iOS device run (no Mac is available);
2. the clinic's confirmation of the support details and the idle time (D12, D15);
3. review and merge of #1–#7.

None of these is an engineering blocker for M04 (section S). None of this is production
readiness.

## B. Original M03 baseline

- **Branch:** `m03-role-dashboards` at `85ee09b`, the same as on GitHub; there were no newer
  commits.
- **Pull requests:** #1–#6 open and stacked. CI on #6 passed (runs 51243968193 and
  51246830187).
- **Report:** `docs/reports/M03_INTEGRATION_AND_DASHBOARD_IMPLEMENTATION_REPORT.md`.
- **Already verified:**
  - M03 criteria D1–D6: backend tests (PGlite and PostgreSQL 17 in CI), Flutter tests and the
    browser check.
- **Open after M03:**
  - Android and iOS devices (B1);
  - the clinic's confirmation of the support details (D12, D15);
  - review and merge.
- The M03 Android run was blocked: the computer had no Android SDK and no phone was connected
  (M03 report, section D). Both are now available.

## C. Actual Windows environment

| Item | Found |
|---|---|
| Operating system | Windows 11 Home (build 26300); 15.7 GB RAM, often only 2–4 GB of memory free |
| Flutter | 3.50.3 stable (framework 493b58a7f9), Dart 3.14.3; no upgrade made |
| Java for Android builds | Android Studio's bundled JDK: OpenJDK 25.0.4.1. `JAVA_HOME` names a JDK 22 that Flutter does not use for Android |
| Android Studio | Installed and open during the work; its settings were not changed |
| `flutter doctor -v` | Android toolchain without errors, "All Android licenses accepted". The Visual Studio warning (Windows desktop apps) is not needed here and was left alone. It also warns about two adb programs (below) |
| adb | Two programs: the SDK's platform-tools 37.0.3, and a separately installed adb 37.0.4 that comes first on `PATH`. The running adb server belonged to the second. Both use protocol 1.0.41, so the SDK's adb worked with it. Every command used the SDK's adb by its full path; neither program was removed and the server was not restarted |
| Global settings | Not changed: no environment variables, `PATH` entries or global Git settings |
| Docker | Not started. Docker Desktop would also start other projects' containers on this machine, which must not be touched. PostgreSQL 17 ran without Docker instead (section L) |

## D. SDK and toolchain

| Component | Required by the project | Found | Status |
|---|---|---|---|
| SDK location | any | `%LOCALAPPDATA%\Android\Sdk`, found by Flutter without `ANDROID_HOME` | Verified |
| SDK Platform | 36 (compileSdk, targetSdk) | 36 (also 37.0) | Verified |
| SDK Platform 34 | firebase_core 5.3.0 and firebase_auth 7.2.0 compile against 34 | Downloaded by the Android Gradle plugin during the first build, under the licence already accepted on this machine; no licence was accepted on the owner's behalf | Verified |
| Build-Tools | 36.0.0 | 36.0.0 | Verified |
| NDK | 28.2.13676358 (Flutter's `ndkVersion`) | 28.2.13676358 in the SDK | Verified. A separate NDK r30 elsewhere on the machine was neither used nor changed |
| Command-line tools | latest | 24.0 | Verified |
| Platform-tools | any recent | 37.0.3 | Verified |
| Gradle wrapper | 9.5.0 | 9.5.0, running on Java 25 (Gradle supports Java 25 from 9.1) | Verified |
| Android Gradle plugin / Kotlin | 9.3.1 / 2.4.20 | as configured; bytecode targets Java 17 (CI builds with Temurin 17) | Verified |
| minSdk | 24 | 24 | Verified |

**Java 25:** no compatibility change was needed. The project's Gradle, AGP and Kotlin versions
build with Android Studio's Java 25, and CI keeps Java 17.

## E. Physical device

| Item | Found |
|---|---|
| Phone | Samsung Galaxy A34 5G (SM-A346E) |
| Android | 16 (API 36), security patch of 5 October 2026 |
| ABIs | arm64-v8a (also armeabi-v7a, armeabi) |
| Screen | 1080 × 2340 px, about 411 dp wide; the owner's font size 1.1 (left as it was) |
| USB debugging | authorised, listed as `device`. The serial number is not recorded in this repository |
| Earlier CIMHANS apps on the phone | none |

**Privacy on the phone:**
- Commands were limited to the app's own package, its log and its own network connections.
- Nothing else on the phone was opened or read, and no setting was changed.
- Screenshots were taken only while the app was in front, with the status bar masked. They stay
  on the development computer and are not committed.

## F. APK build and installation

```bash
flutter build apk --debug --flavor dev --dart-define-from-file=config/dev.json
adb install -r build/app/outputs/flutter-apk/app-dev-debug.apk
flutter run --flavor dev --dart-define-from-file=config/dev.json -d <device>
```

| Check | Result |
|---|---|
| `flutter pub get`, `flutter analyze` | OK; "No issues found!" |
| First build | 5 min 42 s on this machine (of which Gradle 340 s, including the Platform 34 download). Later builds: Gradle about 47 s |
| APK | `com.example.cimhans_care.dev` "CIMHANS Care Dev", version 0.1.0-dev (1), minSdk 24, targetSdk 36. Permissions: INTERNET and ACCESS_NETWORK_STATE, plus two that Firebase and AndroidX declare (READ_GSERVICES, DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION). Native code for arm64-v8a, armeabi-v7a and x86_64; 233 MB (a debug build for three ABIs) |
| Install | "Success" (streamed install). `install -r` keeps the app's data and sign-in. `flutter run` installs and attaches (Impeller on Vulkan) |
| Start | Debug build: 2–3.5 s to the first screen, 5.5 s on the first start after reinstalling |
| Left installed | Yes: the development app, built from this branch (the app's code as in its last commit), for the owner's own testing |
| APK in Git | No: `build/` is ignored |

A release build was not attempted, by design: release builds stop until the official logo files
exist (D1), and the release signing key does not exist yet (M10).

## G. Backend and Auth emulator connectivity

**Set-up:**
- The phone's ports are forwarded to the computer with `adb reverse tcp:3000 tcp:3000` and
  `adb reverse tcp:9099 tcp:9099`; `adb reverse --list` shows both.
- The app then uses `config/dev.json` unchanged: the API at `http://localhost:3000` and the
  emulator at `127.0.0.1:9099`.
- The Auth emulator listens on `127.0.0.1` only. The API did not until D-4 (below) was fixed;
  now it does too. No address of the local network appears anywhere in the configuration.

**Defect D-1 (fixed): a phone could not sign in at all.**
- **What happened:**
  - FlutterFire replaces `localhost` and `127.0.0.1` with `10.0.2.2` for the Auth emulator on
    Android. That is the address at which only the Android emulator reaches the computer.
  - The log said `Mapping Auth Emulator host "127.0.0.1" to "10.0.2.2"`.
  - After about 10 s the app showed "No connection. Check your internet connection and try
    again." (a Firebase network error).
- **Fix:** `connectAuthEmulator` in `lib/core/auth/firebase_auth_gateway.dart` passes
  `automaticHostMapping: false`, so the app uses the configured address exactly as written.
- **Tests:** `test/core/auth/auth_gateway_test.dart`, 3 cases. Without the flag all 3 fail.
- **After the fix:** the mapping line is gone, and the same attempt reaches the emulator ("The
  email address or password is not correct.").
- **Android emulator:** it keeps working with the same `adb reverse`, or with a `10.0.2.2`
  configuration of its own (`config/README.md`).
- **Web:** this code path is not used on the web.

**Defect D-4 (fixed): other devices on the network could reach the development API.**
- **What happened:**
  - Since M01-A, `app.listen(PORT)` has listened on every interface (`0.0.0.0:3000` and
    `[::]:3000`).
  - Whether other devices can connect depends on the computer's firewall. On the development
    computer used here, they could.
  - With the Auth emulator, the API accepts the emulator's unsigned tokens. A device on the same
    network could therefore have acted as any seeded synthetic person.
  - Only synthetic data was held. The request log does not record client addresses, so whether
    any other device connected before the fix is not known.
- **How it was found:** a check of the listening ports (`netstat`), after the phone and browser
  checks in this report.
- **Fix:** a new backend setting, `LISTEN_ADDRESS`. It defaults to `127.0.0.1` in `local` and
  `test`, and stays `0.0.0.0` in `staging` and `production` (a container must listen on its own
  interface). Only IP addresses are accepted.
- **Tests:** `backend/src/core/config/env.spec.ts` covers the defaults for each environment,
  explicit values, and refused values (refused without printing them). With the old default,
  the test fails.
- **After the fix:**
  - the API listens on `127.0.0.1:3000` only;
  - `localhost` works, while `::1` and network addresses get no answer;
  - the browser flow `home` passed;
  - the phone signed in and loaded the parent home through `adb reverse`.

**Network rules, unchanged:**
- Plain HTTP exists only in the `dev` flavor, and only to `localhost`, `127.0.0.1` and
  `10.0.2.2`. Everything else needs HTTPS.
- `staging` and `prod` have no network rules of their own, so Android's default applies:
  HTTPS only.
- A new rule test pins this: `test/core/config/android_network_rules_test.dart`, 6 tests. With
  a LAN address and cleartext added to the manifests, 4 of them fail.

**What the app contacted:** the app's own TCP connections were sampled every 0.5 s on the phone
during sign-in with a code and during dashboard loads. They went only to `127.0.0.1:3000` and
`127.0.0.1:9099`, plus the debug VM service listening on `127.0.0.1`. There were no external
hosts.
- Limits of this check:
  - connections shorter than 0.5 s could be missed;
  - traffic of Google Play services on its own account was not measured. With the emulator,
    Firebase Auth does not need it: app verification is off for testing.

**Network loss:**

| Test | Result |
|---|---|
| API forwarding removed, then Refresh | "We couldn't reach CIMHANS Care. Check your internet connection and try again." with "Try again". The stale data was removed; after restoring, "Try again" reloads |
| Emulator forwarding removed, then sign-in | "Sign-in is not available right now. Please try again later." After restoring, it works |

## H. Parent (on the phone)

| Check | Status |
|---|---|
| Welcome screen: monochrome, the text placeholder logo (D1), "Developer tools" (dev only), content clear of the status and gesture bars | Verified |
| Sign-in with email and password; the keyboard resizes the form; the password is masked | Verified |
| Sample Parent Three home: greeting; child selector with Sample Child Three and Four; "No appointment is booked."; what is due today with its time; this week's counts (to do, waiting for feedback, done); the empty "recent feedback"; care team; clinic announcement; "Need urgent help?"; scrolls to the end | Verified |
| Switching to the other child: that child's activities, counts and care team; nothing of the first child stays on screen | Verified |
| Sample Parent One: only their own child; their appointment "Waiting for the clinic to confirm"; their feedback and care team; nothing of the other family | Verified |
| Support: "Messages are answered during clinic hours. This app is not monitored for emergencies."; urgent-help numbers and the clinic's details and hours (IST), each marked "Not yet confirmed by CIMHANS"; the address without PIN code (D15) | Verified |
| Staff announcement not shown to parents | Verified |
| Settings: signed in as, the optional second step, privacy requests, sign out, sign out of all devices | Verified |
| Privacy requests: the list with its NOT LEGAL TEXT notice; a new "Correct my information" request with synthetic details sent and listed | Verified. "Copy reference" not tapped, so the phone's clipboard was left alone |
| Optional second step: enrol a fictional number; a wrong code ("The code is not correct or has expired…"); the right code; sign out and sign in with a code; remove it again; then sign out everywhere | Verified |
| New parent: create an account (`@example.com`); the verification link opened on the computer from the emulator; "I've opened the link"; details with a fictional mobile number; the two documents marked NOT LEGAL TEXT; refusal without accepting ("Please read and accept the documents to continue."); accepted; the empty home ("Your child's details appear here once the clinic has linked them…") | Verified |
| Sign out: back to the welcome screen | Verified |

## I. Therapist (on the phone)

| Check | Status |
|---|---|
| Sample Speech Therapist signs in with a text-message code: the code from the emulator's list, nothing sent | Verified |
| "Today": greeting and date; assigned patients 1, active home activities 1, waiting for review 0; no appointments today; recent submissions; their one patient with number and service; the staff announcement | Verified |
| Only their own patient (the trainee therapist's patients absent) | Verified on the phone for this therapist; both therapists in `dashboards.spec.ts` |
| Patients, Review, Appointments: "This section will be added in a later version of the app." | Placeholder (M04–M06) |
| More: Messages, Reports, Availability, Resources, Settings | Placeholders except Settings |
| Settings: "Staff accounts always need this second step" (no remove option) | Verified |
| 60 s in the background (Home key): same screen, still signed in | Verified. Phones have no idle lock (AUTH-11 is for staff web sessions; K) |

## J. Clinic admin (on the phone)

| Check | Status |
|---|---|
| Sample Clinic Admin signs in with a text-message code | Verified (the first attempt was interrupted by Android's "save password" prompt; K) |
| Overview: patients (registered, active, prospective); appointments today and this week; today's completed, did-not-attend and cancelled; the week chart; employees; home activities; needs attention (booking requests, guardian verifications, escalations, open invitations); the staff announcement | Verified |
| "Show as table" ↔ "Show as chart" (day, confirmed, cancelled) | Verified |
| No child's or parent's name and no patient number anywhere on the overview (accessibility tree searched) | Verified |
| More: Guardians, Parents, Employees, Allocation, Services, Announcements, Billing, Analytics, Settings | Placeholders (M04–M08); Billing has no payments (D14) |
| Settings: the staff second step; sign out | Verified |
| Super admin and front desk | Not signed in on the phone; their overview sections are covered by `dashboards.spec.ts` |

## K. Mobile authentication, session and role separation

| Check | Status |
|---|---|
| Session restored: after a warm restart, after a cold start, after reinstalling (`install -r`) | Verified |
| Sign out; sign out of all devices | Verified |
| Wrong password and wrong code messages | Verified |
| Shell by account type: each account opened only its own shell; there is no role switcher | Verified |
| Android back button, defect **D-2 (fixed)** | Verified after the fix |
| On-screen keyboard (adjustResize) | Verified |
| Logs (`logcat`): the app writes only the debug VM service address | Verified |
| Firebase SDK logs (`logcat`) | Observation: they show the email address at INFO level ("Logging in as …"); no names, tokens, phone numbers, codes or patient numbers |
| `FLAG_SECURE` | Not set: Android's recent-apps preview and screenshots show screen content. Decision for M09 (P) |
| Android autofill | It offered once to save a staff password; nothing was saved. Policy decision for M09 (P) |
| Idle lock on phones | None, as specified: AUTH-11 covers staff web sessions only. Whether staff phones need an app lock is open (P) |
| Back on the second-factor page | Closes the app (the sign-in steps are top-level pages); reopening showed the welcome screen. Observation, not fixed |
| Notifications | None exist yet (M07) |

**Defect D-2:**
- **Before the fix:** on the first screen of any destination other than the first, Android's
  back button closed the app. For example, a parent on Support → back → More → back, and the
  app closed.
- **Fix:** `RoleShell` (`lib/features/shells/role_shell.dart`) now handles back in a fixed
  order:
  1. pages inside a destination close first;
  2. on another destination's first screen, back returns to the first destination;
  3. only there does back close the app, as Android's guidelines ask.
- **Tests:** `test/core/routing/app_router_test.dart`, per account type plus a second-destination
  case. With the old behaviour, 4 of them fail.
- **On the phone:** Support → More → Home → the app closes.
- **Web:** the browser's own history is not affected.

**Small observation:** Support opens from the parent home but belongs to More, so back from
Support goes to More, then Home. This is for a UI review, not a defect.

## L. Browser verification

**PostgreSQL 17 set-up:**
- Docker could not be used without disturbing other projects (C). PostgreSQL 17.12 ran from
  EDB's portable binaries in a temporary folder instead; their signature was checked as
  EnterpriseDB Corporation.
- The server listened on `127.0.0.1:55432` only, with a random password that was never printed
  or stored in the repository.
- Set-up: migrations 0001–0010 applied, then the reference seeds and the synthetic dev seeds.
- The API ran on it with the emulator.
- The check ran with `WEB_CHECK_DATABASE_URL`, set in the environment only.
- Afterwards the server was stopped and its folder deleted. The existing development database
  (`backend/.local/pgdata`) was backed up first and was not reset.

Results: `node infrastructure/local/web-check/web-check.mjs`, all flows, web build of this
branch. The whole run took 4.5 minutes. Every flow contacted only the app, the API and the
emulator.

| Flow | Result | Requests |
|---|---|---|
| parent | Passed | 86 |
| staff | Passed | 93 |
| security | Passed | 71 |
| invitation, including a real invitation from the super admin accepted with the documents, the second factor and the therapist area (an M03 gap) | Passed | 141 |
| consent: renewed documents for Sample Parent Two, refusal, then acceptance (an M03 gap) | Passed | 69 |
| password | Passed | 39 |
| offline | Passed | 66 |
| home | Passed | 79 |
| today | Passed | 50 |
| overview | Passed | 78 |
| privacy | Passed | 41 |
| account: a deactivated parent sees that the account is not active, and signs out (an M03 gap) | Passed | 32 |

Summary line: "passed: parent, staff, security, invitation, consent, password, offline, home,
today, overview, privacy, account; passed in part: none; skipped: none; failed: none". The
PostgreSQL 17 server log has no errors from the run.

**Development database (PGlite):** `home`, `today` and `overview` passed earlier on 23
December. After the PostgreSQL 17 run, `today` and `overview` passed again. `home` failed once
("timed out waiting for the address /parent"):
- the API in watch mode (`npm run start:dev`) had restarted in the middle of the flow, so the
  app said it could not reach the API;
- no source file had changed, and the cause of the restart was not found;
- the re-run passed, with no restart during it.

A phone that sends a request during such a restart should get the same "couldn't reach"
message, with "Try again" working once the API is back, as in the network-loss test
(section G). This is expected from the app's error handling, not observed
(`docs/operations/android-device-testing.md`).

## M. Defects discovered and resolved

| ID | Found by | Effect | Fix | Regression test | Status |
|---|---|---|---|---|---|
| D-1 | Phone sign-in | No sign-in possible on a physical phone: FlutterFire's `10.0.2.2` mapping | `automaticHostMapping: false` (`connectAuthEmulator`) | `auth_gateway_test.dart` (3; fail without the fix) | Verified |
| D-2 | Phone back button | The app closed from another destination's first screen | `PopScope` in `RoleShell` | `app_router_test.dart` (4 fail without the fix) | Verified |
| D-3 | Build | The Kotlin Gradle plugin's `android/.kotlin/` session data was not ignored | `android/.gitignore` | (none needed) | Verified |
| D-4 | Port check | The development API listened on every interface; other devices on the network could reach it | `LISTEN_ADDRESS`, default `127.0.0.1` for `local` and `test` | `env.spec.ts` (fails with the old default) | Verified |
| Docs | Set-up | `config/README.md` described only the Android emulator. Nothing mentioned Platform 34 | `config/README.md`, `docs/operations/android-device-testing.md`, `apps/cimhans_care/README.md` | Android network rule test | Verified |

**Observations, not changed (decisions or later milestones):**
- `FLAG_SECURE`.
- The Firebase SDK's email in `logcat`. A release build could remove SDK logging (R8 rules) in
  M09.
- The autofill prompt.
- No app lock on staff phones.
- Back on the second-factor page closes the app.
- Support's back order.
- API watch-mode restarts in development.

## N. Automated test results

| Check | Result |
|---|---|
| `dart format --output=none --set-exit-if-changed .` | 100 files, 0 changed |
| `flutter analyze` | No issues found |
| `flutter test --concurrency=1` | **541 passed** (528 at M03; 13 new: 3 D-1, 4 D-2, 6 network rules), 0 failed. Golden images unchanged |
| Mutation checks | D-1: 3 fail without the fix. D-2: 4 fail. Network rules: 4 fail with broken rules. All restored |
| Backend | Changed only for D-4 (configuration and `main.ts`; `database/` unchanged). `format:check`, `lint` and `typecheck` clean; `env.spec.ts` 11 passed. Complete suite (`npm test`, PGlite, one worker): 30 files passed, 2 skipped (the emulator suites, which run in their own CI job); **262 passed** (261 at M03, plus 1), 14 skipped |
| Browser check | Section L |

Coverage thresholds, tests and golden images were not lowered, disabled or regenerated.

## O. GitHub and CI

- **Branch:** `m03-5-android-verification`, pushed by name; pull request **#7**, base
  `m03-role-dashboards`.
- **Commits:** small and separate:
  - D-1;
  - D-2;
  - the network rule test;
  - `.gitignore`;
  - the documents;
  - D-4.
- **Before pushing,** every outgoing commit was scanned for credentials, tokens, private keys,
  `.env` files, signing keys, database dumps, device identifiers, personal contact details,
  real patient information, screenshots and machine-specific paths. Nothing was found.
- **CI:** run 51411849366 for the first six commits (`a48260d`) passed all 7 jobs:
  - Flutter, with its Android and iOS builds;
  - the backend on PGlite and on PostgreSQL 17;
  - real emulator tokens;
  - the PostgreSQL 17 logging check.

  The run for the later commits (D-4 and this report) is shown in the pull request; this report
  claims no result for it.
- **Merge order** (none merged in this assignment): #1 → #2 → #3 → #4 → #5 → #6 → #7, each
  after review. #7 contains only M03.5 changes on top of #6.

## P. Outstanding clinic decisions

| Decision | State |
|---|---|
| D1 official logo files | Missing: release builds stop; the app shows the text placeholder and black placeholder icons |
| D2 hosting, D3 Firebase project | Defaults documented; no real project used |
| D8 guardian verification procedure, D11 staff roles | Needed for M04 |
| D12 messaging policy, urgent-help numbers, notice text | Development values, marked unconfirmed |
| D14 payments | Disabled |
| D15 address, PIN code and hours | Development reference, marked unconfirmed; PIN left empty |
| Staff idle time (30 minutes) | Development value, not clinic policy |
| ADR-020 (web second factor, App Check) | Proposed |
| Legal texts | NOT LEGAL TEXT placeholders |
| Application id `com.example.cimhans_care` | Placeholder until CIMHANS confirms the store identity |
| New from M03.5, for M09 with CIMHANS | Block screenshots and recent-apps previews (`FLAG_SECURE`)? Let the phone's password manager save staff passwords? An app lock or idle sign-out for staff phones? |

## Q. Platform limitations

- **iOS:** not run. There is no Mac, and iOS flavors need Xcode. The iOS app builds in CI
  (debug, unsigned).
- **Phones:** one phone (Samsung, Android 16). Other makers, older Android versions and small
  screens were not tried on a device; the golden tests cover 360 dp layouts.
- **Not tried on the phone:** landscape; larger text sizes; TalkBack; dark mode; locking the
  phone with the app open; a physical keyboard; the app being killed for memory; real Wi-Fi or
  mobile data (the API and emulator run on the computer).
- **Build:** the debug build is slower than a release build. Release builds wait for D1 and
  M10 signing.
- **Sign-in:** the Auth emulator stands in for Firebase. Real text messages, App Check and Play
  Integrity are untested until a real project exists (D3, ADR-020).

## R. Restart instructions

`docs/operations/android-device-testing.md` covers:
- starting the Auth emulator and the API;
- forwarding the ports again after reconnecting;
- installing or starting the app;
- giving the seeded people emulator sign-ins (browser-check flows);
- reading verification links and text-message codes;
- what the app's error messages usually mean;
- stopping everything safely.

The browser check is described in `infrastructure/local/web-check/README.md`.

## S. M04 entry criteria

1. **Merge:** the owner reviews and merges #1–#7 in order. Alternatively, M04 is stacked on #7
   by agreement.
2. **Brief:** write `docs/milestone-briefs/m04-clinic-management.md` from M04's criteria E1–E8.
3. **Decisions:** ask CIMHANS for D8 (guardian verification procedure) and D11 (staff roles),
   and for D15's confirmation. D5 (service durations and fees) is needed for the values of
   E6, not for its screens.
4. **Keep the release blockers:**
   - D1 logo;
   - D3 Firebase;
   - D14 payments;
   - the legal texts;
   - M09 professional reviews;
   - M10 sign-offs.
5. **Device checks:** keep the Android device run as a check for M04's screens (this guide). An
   iOS run waits for a Mac.

Nothing of M04 was started in M03.5.
