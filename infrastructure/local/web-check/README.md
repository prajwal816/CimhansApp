# Web check (development only)

Drives the web app in a real browser through the sign-in flows, against the Firebase Auth
emulator and the local API, and fails if the page tries to contact any other server
(ADR-016). Unit and widget tests use a fake identity provider; this check runs the real
Firebase SDK, the real API and the real database, which is where problems such as a request the
identity provider refuses show up.

It starts headless Chrome, Chromium or Edge with a fresh profile and a phone user agent (on
phones the Firebase SDK's pop-up resolver would load a script from Google at start-up;
`web/flutter_bootstrap.js` starts Firebase Auth without one, and the `parent` flow checks that
through the SDK's public API). The page's requests to any server other than the app, the API
and the emulator are recorded, refused and fail the check, and the browser cannot look up any
other server's address, so nothing reaches another server even when the check fails. The steps
use Flutter's accessibility tree, so they also show that the screens' buttons and fields are
labelled.

| Flow | Steps |
|---|---|
| `parent` | Create a sign-in, open the verification link from the emulator, register (name, mobile number, documents), open Settings, sign out of all devices, a wrong password (message), sign in, open the app again (still signed in) |
| `staff` | Sign in as the seeded Sample Speech Therapist, set up the text-message second factor (a wrong code first), sign out, sign in with a code, open the app again |
| `security` | Sample Parent One adds the optional text-message second factor in Settings (AUTH-04), signs out, signs in with a code, removes it again (the emulator then ends the sign-in) and signs in with the password alone |
| `invitation` | A link without a token; a token the API does not know, through sign-up and email verification to the "no longer valid" message; then* a real invitation from the super admin, accepted with the documents, the second factor set up, the therapist area, open the app again |
| `consent` | Sample Parent Two signs in to the updated-documents screen (NOT LEGAL TEXT placeholders shown), submits without accepting (message), accepts, reaches the parent area, opens the app again* |
| `password` | Sample Parent One asks for a password reset, chooses a new password through the emulator, the old password is refused (message), the new one works |
| `offline` | Sample Parent One signs in; with the API unreachable the reopened app says so; "Try again" works once the API is back |
| `account` | * A parent account the clinic deactivated signs in: the account screen says the account is not active; signing out works |
| `privacy` | A new parent opens Settings → Privacy requests (AUTH-13): the empty list and the NOT LEGAL TEXT notice; sending without a kind (message); asking to delete the account opens a confirmation, cancelled; a correction with details is sent and confirmed; the API holds exactly that one request; the list shows it with its reference |
| `home` | Sample Parent Three (M03): the greeting; one child, then the other, without the first one's activity or care team staying on screen; "Need urgent help?" → Support (the notice, the urgent-help numbers marked not confirmed, the clinic's details and hours); three hours "later" still signed in (parents have no idle lock); open the app again; sign out; Sample Parent One then sees their own child and nothing of the other family |
| `today` | Sample Speech Therapist (sets up the second factor): the counts and their own patient, none of another therapist's; the idle lock (AUTH-11): a click on the accessibility tree, as a screen reader sends it, counts as activity; 31 minutes "later" without input the sign-in screen says why the session ended |
| `overview` | Sample Clinic Admin (sets up the second factor): every section of the overview, the weekly chart and "Show as table", no child's name anywhere; open the app again |
| `family` | M04 workflows 1, 2 and 5. A new parent registers a child (a missing first name first; the date of birth typed day first into the date picker's input mode; the relationship; the details checked once more before sending) and sees the request pending. Sample Clinic Admin (sets up the second factor) finds it in the verification queue and verifies the relationship with a method, a note and chosen permissions (booking and messages on, reports and billing off), opens the patient, activates it and, from the patient's record, assigns speech therapy to Sample Speech Therapist (the form opens below the record and returns to it). The therapist (sets up the second factor) sees the patient's overview with the guardian and the sections of later milestones. The parent sees the patient number, the four permissions and the care team, and no email address. The admin (signs in with a code) ends the assignment and turns booking off: the parent's next request shows both. The admin revokes the relationship: the parent's list is empty and the child's address answers "We couldn't find this." |
| `clinic` | M04 workflows 3, 7, 8 and 9. Sample Clinic Admin (sets up the second factor): a therapist address leads back to the admin area; a new employee (the notice that a profile grants nothing yet) gets an invitation (work email, Front desk); a new service CIMHANS has not configured is not ready for parent booking and offered by no employee, turning parent booking on is refused, and the catalogue shows it without duration or fee and not bookable; the clinic's details are marked as not confirmed by CIMHANS. Sample Super Admin (sets up the second factor) searches the audit log by action, finds the service's creation and who made it, and exports the result right after signing in (the export needs a recent sign-in): the CSV has the documented columns (no IP address), only entries of that action, and no cell a spreadsheet would read as a formula |

\* Needs `WEB_CHECK_DATABASE_URL` (below); without it these parts are skipped and reported as
skipped, never as passed. `consent` runs without it only while Sample Parent Two has not yet
accepted the documents (a fresh development database).

Opening the app again matters: a browser that kept a sign-in restores it while Firebase starts,
before the app could point Firebase at the emulator. Each flow starts with a new browser profile.

The dashboard flows make the window 412 × 3200 pixels: Flutter puts only what is on screen into
the accessibility tree, and a "not shown" check must cover the whole page. Their idle-lock steps
set the page's own clock (`Date.now`) ahead instead of waiting half an hour; reloading the page
undoes it. When a step times out, the flow's folder also gets `timeout-semantics.txt`, the
accessibility tree's labels at that moment.

## Run

Node 24 and Chrome, Chromium or Edge. The backend's dependencies must be installed
(`npm ci` in `backend/`): the check uses the firebase-admin and pg packages from there.

Steps 1–3 each in their own terminal:

```bash
# 1. Auth emulator, in infrastructure/local/firebase-emulator/
npm start

# 2. API on http://localhost:3000 using the emulator, in backend/. backend/.env needs
#    FIREBASE_PROJECT_ID, FIREBASE_AUTH_EMULATOR_HOST and CORS_ORIGINS as in .env.example.
#    For every flow, use PostgreSQL 17 (infrastructure/local/compose.yaml) as DATABASE_URL.
npm run db:setup:dev
npm run start:dev

# 3. The web build with the dev configuration on http://localhost:8080, in apps/cimhans_care/
flutter build web --dart-define-from-file=config/dev.json --no-web-resources-cdn
python -m http.server 8080 --bind 127.0.0.1 --directory build/web

# 4. The check, from the repository root
node infrastructure/local/web-check/web-check.mjs                 # all flows
node infrastructure/local/web-check/web-check.mjs --flow staff    # one flow
```

For the parts marked * set `WEB_CHECK_DATABASE_URL` to the API's database, PostgreSQL on this
machine (the same URL as the API's `DATABASE_URL`; the check refuses any other host). It is read
from the environment only, so that the password does not appear on a command line. With PGlite
the API holds the database alone, so these parts cannot run.

Any static file server will do for step 3; the check opens the app as http://localhost:8080, the
origin the API allows. Rebuild after changing the app.

Options: `--chrome PATH` (or `CHROME_PATH`) when the browser is not found; `--out DIR` for the
screenshots, the requests and the console output of each flow (default: a new folder in the
system's temporary folder); `--app`, `--api`, `--emulator` for other addresses; `--port` for the
browser's DevTools port (9333). Exit code 0 when no flow failed, 1 when one failed; skipped
flows and parts are listed in the last line.

## What it changes

- Emulator accounts (in memory, gone when the emulator stops). The seeded accounts it signs in
  with (Sample Speech Therapist, Sample Super Admin, Sample Clinic Admin, Sample Parent One, Two
  and Three) get a fresh emulator sign-in with the dev seed's uid on every run; the super admin
  also gets a text-message factor, as creating invitations requires, and the staff flows set one
  up in the app.
- The local development database, per run: one more synthetic parent ("Sample Web Check
  Parent"). With `WEB_CHECK_DATABASE_URL` also: a synthetic employee "Sample Web Check Invitee
  <run>" with its invitation and therapist account; "withdrawn" consent records that make the
  documents pending again for Sample Parent Two (consent records are append-only); a deactivated
  synthetic parent ("Sample Web Check Inactive Parent").
- The M04 flows, per run, with or without `WEB_CHECK_DATABASE_URL`: a synthetic parent ("Sample
  Web Check Family Parent") and child ("Sample Web Check Child <run>"), registered, verified,
  activated, assigned to Sample Speech Therapist, the assignment ended and the relationship
  revoked; a synthetic employee ("Sample Web Check Assistant <run>") with an open invitation; an
  inactive service ("Sample Web Check Service <run>") without duration or fee, which parents
  cannot book; and the audit entries of all of it. Nothing is deleted (the API deletes none of
  these records, and the database refuses deletes of accounts, patients, relationships and
  assignments), so each run adds its own.

Nothing else: the identity provider is always the emulator (the script refuses an emulator or a
database that is not on this machine), and the people are synthetic.

## Limits

- The steps find buttons and fields by their English texts.
- Password reset: the emulator's own page for the reset link is replaced by the REST call it
  makes (`accounts:resetPassword`); a real project shows Firebase's page.
- Used, revoked, expired and unknown invitation tokens get the same answer from the API (by
  design), so the unknown token stands for all of them.
- With the emulator, text-message codes need no reCAPTCHA. With a real Firebase project the web
  SDK loads reCAPTCHA from Google for text messages: an open question
  (`docs/decisions/ADR-020-web-second-factor-and-app-check.md`).
