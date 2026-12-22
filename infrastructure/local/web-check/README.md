# Web check (development only)

Drives the web app in a real browser through the sign-in flows, against the Firebase Auth
emulator and the local API, and fails if the page tries to contact any other server
(ADR-016). Unit and widget tests use a fake identity provider; this check runs the real
Firebase SDK, the real API and the real database, which is where problems such as a request the
identity provider refuses show up.

It starts headless Chrome, Chromium or Edge with a fresh profile and a phone user agent (on
phones the unpatched Firebase SDK would load a script from Google at start-up). The page's
requests to any server other than the app, the API and the emulator are recorded, refused and
fail the check, and the browser cannot look up any other server's address, so nothing reaches
another server even when the check fails. The steps use Flutter's accessibility tree, so they
also show that the screens' buttons and fields are labelled.

| Flow | Steps |
|---|---|
| `parent` | Create a sign-in, open the verification link from the emulator, register (name, mobile number, documents), open Settings, sign out of all devices, sign in again, open the app again (still signed in) |
| `staff` | Sign in as the seeded Sample Speech Therapist, set up the text-message second factor (a wrong code first), sign out, sign in with a code, open the app again (still signed in) |

Opening the app again matters: a browser that kept a sign-in restores it while Firebase starts,
before the app could point Firebase at the emulator. Each launch starts with a new browser
profile.
| `invitation` | An invitation link without a token says so; with a token it survives the start-up and leads to the invited sign-up |

## Run

Node 24 and Chrome, Chromium or Edge. The backend's dependencies must be installed
(`npm ci` in `backend/`): the staff flow creates the therapist's emulator sign-in with the
firebase-admin package from there.

Steps 1–3 each in their own terminal:

```bash
# 1. Auth emulator, in infrastructure/local/firebase-emulator/
npm start

# 2. API on http://localhost:3000 using the emulator, in backend/. backend/.env needs
#    FIREBASE_PROJECT_ID, FIREBASE_AUTH_EMULATOR_HOST and CORS_ORIGINS as in .env.example.
npm run db:setup:dev
npm run start:dev

# 3. The web build with the dev configuration on http://localhost:8080, in apps/cimhans_care/
flutter build web --dart-define-from-file=config/dev.json --no-web-resources-cdn
python -m http.server 8080 --bind 127.0.0.1 --directory build/web

# 4. The check, from the repository root
node infrastructure/local/web-check/web-check.mjs                 # all flows
node infrastructure/local/web-check/web-check.mjs --flow staff    # one flow
```

Any static file server will do for step 3; the check opens the app as http://localhost:8080, the
origin the API allows. Rebuild after changing the app.

Options: `--chrome PATH` (or `CHROME_PATH`) when the browser is not found; `--out DIR` for the
screenshots, the requests and the console output of each flow (default: a new folder in the
system's temporary folder); `--app`, `--api`, `--emulator` for other addresses; `--port` for the
browser's DevTools port (9333). Exit code 0 when every flow passed, 1 when one failed.

## What it changes

- Emulator accounts (in memory, gone when the emulator stops). The therapist's emulator sign-in
  (uid `dev-speech-therapist`, as in the dev seed) is recreated on every run.
- The local development database gets one more synthetic parent per run
  ("Sample Web Check Parent", `sample.web.check.<run>@example.com`).

Nothing else: the identity provider is always the emulator (the script refuses an emulator that
is not on this machine), and the people are synthetic.

## Limits

- The steps find buttons and fields by their English texts.
- Accepting an invitation end to end needs an invitation created by an admin with a second
  factor; the `invitation` flow covers the link, and the widget tests cover the acceptance.
- With the emulator, text-message codes need no reCAPTCHA. With a real Firebase project the web
  SDK loads reCAPTCHA from Google for text messages: an open question (`docs/08-milestones.md`,
  M02).
