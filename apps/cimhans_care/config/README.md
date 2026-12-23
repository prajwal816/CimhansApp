# App configurations

Every run, build and device test of the app gets exactly one of these files:

```bash
flutter run   --dart-define-from-file=config/dev.json
flutter build web --release --dart-define-from-file=config/staging.json   # or use tool/build_release.*
```

| Key | Meaning |
|---|---|
| `CIMHANS_ENV` | `dev`, `staging` or `prod`. Developer tools (design gallery, diagnostics) exist only in `dev`. |
| `CIMHANS_API_BASE_URL` | API origin without a path (the API paths include `/api/v1`). Must be `https` outside `dev`. |
| `CIMHANS_FIREBASE_PROJECT_ID`, `CIMHANS_FIREBASE_API_KEY`, `CIMHANS_FIREBASE_APP_ID`, `CIMHANS_FIREBASE_MESSAGING_SENDER_ID` | The Firebase project used for sign-in (decision D3): all four or none. None means the build cannot sign in; the welcome screen says so. |
| `CIMHANS_AUTH_EMULATOR_HOST` | `dev` only, and required there: `host:port` of the Firebase Auth emulator (`infrastructure/local/firebase-emulator`). `dev` must use a `demo-` project, which exists only in the emulator; `staging` and `prod` refuse both. |

- **No secrets here.** Everything in these files is compiled into the app and readable by anyone
  who has it. Keys and passwords belong on the server (Secret Manager), never in the app.
  Firebase's web settings, the API key included, identify the project and are public by design;
  the project restricts what they allow (API key restrictions, authorised domains: M10).
- `staging` and `prod` point to `.invalid` placeholder addresses until hosting is decided
  (decision D2 in `docs/00-plan-review.md`). Builds for them cannot reach any server until then.
  Their Firebase values stay empty until CIMHANS has its Firebase projects (D3), so these builds
  cannot sign in.
- Sign-in in `dev` needs the Auth emulator: `npm start` in `infrastructure/local/firebase-emulator`
  (no account or credentials; sign-in data disappears when it stops). Nothing is sent: email
  verification links appear in the emulator's terminal output, and SMS codes are listed at
  `http://127.0.0.1:9099/emulator/v1/projects/demo-cimhans-care/verificationCodes`.
- On the web, Firebase restores a kept sign-in before the app can point it at the emulator. A
  `dev` build therefore keeps the emulator's address in the browser's local storage
  (`[DEFAULT]-firebaseEmulatorOrigin`: an address, not a token) and reconnects to it at the next
  start; without it the kept sign-in would be checked with Firebase's real servers. A browser
  that kept a sign-in from a build before this setting shows once that sign-in is not available
  (`emulator-config-failed` in the console): reload the page. Builds without the emulator never
  use a kept address. `infrastructure/local/web-check` checks this in a real browser.
- The Firebase SDK puts a "Running in emulator mode" notice at the bottom of every `dev` web
  page. It can cover the labels of the bottom navigation; it is not part of the app's design and
  appears only with the emulator.
- `dev` expects the backend on `http://localhost:3000` (`npm run start:dev` in `backend/`). Its
  CORS allow-list contains `http://localhost:8080`, the port that `web_dev_config.yaml` gives
  `flutter run -d chrome --dart-define-from-file=config/dev.json`.
- An Android phone connected by USB uses `dev.json` unchanged. First forward the phone's two ports
  to the computer: `adb reverse tcp:3000 tcp:3000` and `adb reverse tcp:9099 tcp:9099` (again
  after every reconnection; `adb reverse --list` shows them). Nothing is opened on the network:
  the API and the emulator listen on `127.0.0.1` only (the API's `LISTEN_ADDRESS`).
  The app uses the configured addresses exactly as written: FlutterFire would replace the Auth
  emulator's `127.0.0.1` with `10.0.2.2` on Android, which a phone cannot reach, so the app turns
  that off (`connectAuthEmulator`).
- The Android emulator can use the same `adb reverse` commands. Without them it reaches the
  computer at `10.0.2.2`: copy `dev.json` to an ignored `dev.local.json` with
  `http://10.0.2.2:3000` and `10.0.2.2:9099`. Only the `dev` flavor may use plain HTTP, and only
  to `localhost`, `127.0.0.1` and `10.0.2.2`.
- Android also has product flavors `dev`, `staging` and `prod` (different application ids, so
  the three can be installed side by side): add `--flavor <environment>` on Android. The app
  refuses to start when the flavor and `CIMHANS_ENV` name different environments.
