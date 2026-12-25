# Security backlog

Security items that are known, written down and not yet decided or built. None of them is
approved clinic policy: each needs a decision by CIMHANS, a later milestone, or both. Kept up to
date by every milestone report; the origin column names the report that found the item. Nothing
here makes the app production-ready (M09 security review, M10 sign-offs).

| # | Item | Current state | Decision or work needed | When |
|---|---|---|---|---|
| S1 | App lock for staff on phones | Staff web sessions sign out after the idle time (AUTH-11, 30 minutes, a development value). The Android and iOS apps have no idle sign-out and no app lock. Since M04, staff phones show patients' administrative details, guardians' contact details (where the link allows messages) and the therapist's patient overview. | CIMHANS: should staff phones sign out when idle, or ask for the phone's lock (biometric or PIN) when the app is opened? Then implement and test on a device. | M09 (decision), then the next milestone |
| S2 | Screenshots and the recent-apps preview | `FLAG_SECURE` is not set: Android's recent-apps preview and screenshots show what is on screen (M03.5 observation; unchanged in M04). | CIMHANS: block screenshots and previews for staff, for everyone, or not at all? Blocking also blocks screenshots that families take for their own records. | M09 |
| S3 | Password managers and autofill | Android offered once to save a staff password (M03.5); nothing was saved. | CIMHANS: allow the phone's password manager for staff passwords (usually safer than reused passwords), or turn autofill off for staff sign-in? | M09 |
| S4 | Email address in the Firebase SDK's Android log | The Firebase Android SDK writes "Logging in as" with the email address at INFO level to `logcat` (M03.5). The app's own logs contain no personal data. | Remove the SDK's logging from release builds (R8 rules) and verify with a release build on a device. | M09 |
| S5 | Release signing | There is no release signing key; release builds also wait for the logo files (D1). Debug builds are signed with the local debug key, which is never committed. | Create and store the release key outside the repository (Play App Signing); document who holds it. | M10 |
| S6 | Production sign-in | Only the Firebase Auth emulator is used (demo project). No real Firebase project, no real text messages, no App Check, no Play Integrity. | D3 (Firebase project) and ADR-020 (authenticator app for staff, SMS and reCAPTCHA on the web, App Check). | D3, then M09/M10 |
| S7 | Back on the second-factor page (Android) | Back on the second-factor sign-in step closes the app; opening it again shows the welcome screen (M03.5 observation). Not a data exposure: the sign-in is not completed. | Decide whether Back should return to the password step; fix with a test. | Next sign-in work |
| S8 | Step-up inside the app | Actions that need a recent sign-in (roles, invitations, clinical access, staff account status, parent deactivation, audit export) answer `reauthentication_required`; the app explains it and offers to sign out, so that signing in again gives a recent sign-in (M04 brief, decision 28). There is no in-app re-authentication. | In-app re-authentication with the identity provider once D3 is decided. | With S6 |
| S9 | Audit export on phones | The export file is saved by the web app only; the Android and iOS apps say that the export is available on the web, so no exported audit data is stored on phones (M04 brief, decision 29). | Keep unless CIMHANS needs exports on phones; then decide where such files may be stored. | — |
| S10 | Rate limits with several API instances | Counted in memory per instance (ADR-019). | A shared store before more than one instance serves requests. | M10 |
| S11 | Staff idle time | 30 minutes (`security.staff_idle_lock_minutes`) is a development value. | CIMHANS sets the value. | M09 |

## Kept as they are (do not undo)

- The development API listens on `127.0.0.1` only (`LISTEN_ADDRESS`, M03.5 D-4); phones reach it
  through `adb reverse`, never through the network.
- The Auth emulator and the database listen on `127.0.0.1` only.
- No Windows Firewall rule or other system setting was changed for development or testing; such
  changes need separate authorisation.
- The web app loads nothing from third-party servers (ADR-016).
- Tokens stay with the Firebase SDK; no tokens or health data in SharedPreferences or browser
  storage.
