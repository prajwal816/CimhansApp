# Testing the development app on an Android phone (USB)

Development only. The `dev` build talks to the API and the Firebase Auth emulator on the
computer through the USB cable (`adb reverse`); nothing is opened on the network and no real
Firebase project is used. Everyone in it is synthetic. Verified on a Samsung Galaxy A34 with
Android 16 (`docs/reports/M03_5_PHYSICAL_ANDROID_VERIFICATION_REPORT.md`).

## What has to run on the computer

| What | Where | Command | Address |
|---|---|---|---|
| Firebase Auth emulator | `infrastructure/local/firebase-emulator/` | `npm start` | `127.0.0.1:9099` |
| API with the development database | `backend/` | `npm run start:dev` | `http://localhost:3000` |

The phone needs both while the app is used: sign-in goes to the emulator, everything else to
the API. The emulator keeps accounts in memory only: when it stops, every sign-in it knows is
gone (the database keeps its people). The phone must stay connected by USB, because the
forwarded ports go through the cable.

Both listen on `127.0.0.1` only (for the API, the `LISTEN_ADDRESS` default in `local`), so no
other device on the network can reach them. Keep it that way: the emulator's tokens are
unsigned, and the phone needs nothing more than `adb reverse`.

`backend/.env` (from `.env.example`) must point the API at the emulator. If it has no Firebase
lines, start the API with them in the environment instead (bash):

```bash
FIREBASE_PROJECT_ID=demo-cimhans-care FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099 npm run start:dev
```

`npm run db:setup:dev` creates the development database the first time (stop `start:dev` first).
It is safe to run again: it applies only missing migrations and seeds.

## Phone

1. Developer options → USB debugging on; connect by USB and allow the computer's key.
2. Use the SDK's adb (`%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe` on Windows) if several
   are installed. `adb devices` lists the phone as `device`.
3. Forward the phone's two ports to the computer, after every reconnection:

   ```bash
   adb reverse tcp:3000 tcp:3000
   adb reverse tcp:9099 tcp:9099
   adb reverse --list          # shows both
   ```

4. Install and start, in `apps/cimhans_care/` (the device name from `flutter devices`):

   ```bash
   flutter run --flavor dev --dart-define-from-file=config/dev.json -d <device>
   # or build once and install without a Flutter session:
   flutter build apk --debug --flavor dev --dart-define-from-file=config/dev.json
   adb install -r build/app/outputs/flutter-apk/app-dev-debug.apk
   ```

   The app is "CIMHANS Care Dev" (`com.example.cimhans_care.dev`), installed beside anything
   else. `install -r` keeps its data and sign-in. APK files are never committed.

The first build downloads Android SDK Platform 34 if it is missing (the Firebase plugins compile
against it) under the licence already accepted with `flutter doctor --android-licenses`.

## Signing in

- Seeded people (Sample Parent One, Two and Three, Sample Speech Therapist, Sample Clinic
  Admin, Sample Super Admin) have an emulator sign-in only after the browser check has run once
  since the emulator started: `node infrastructure/local/web-check/web-check.mjs --flow home`
  (parents), `--flow today` (therapist), `--flow overview` (clinic admin). The addresses and
  passwords are the synthetic ones in `infrastructure/local/web-check/web-check.mjs`. These
  flows need the web build on `http://localhost:8080` (`infrastructure/local/web-check/README.md`).
- Staff sign in with a text-message code. Nothing is sent: the emulator lists the codes at
  `http://127.0.0.1:9099/emulator/v1/projects/demo-cimhans-care/verificationCodes` (open it on
  the computer; the newest entry is last).
- A new parent: "Create a parent account" with an `@example.com` address. The verification link
  is printed by the emulator and listed at
  `http://127.0.0.1:9099/emulator/v1/projects/demo-cimhans-care/oobCodes`; open it on the
  computer, then tap "I've opened the link". Use fictional numbers (for example `+1555555…`).
  The account lasts until the emulator stops; after that, register with another address.

## Device checks: larger text, rotation, dark mode, TalkBack

Change only what the check needs, and note the phone's own values first so they can be set back
afterwards:

```bash
adb shell settings get system font_scale             # larger text: settings put … font_scale 2.0
adb shell settings get system accelerometer_rotation # landscape: put … accelerometer_rotation 0,
adb shell settings get system user_rotation          #   then put … user_rotation 1
adb shell cmd uimode night                           # dark mode: cmd uimode night yes | no
```

TalkBack, the first time it is turned on, opens its own tutorial and asks to make and manage
phone calls. Both take over the phone until they are answered on the phone; the permission is not
needed for testing ("Don't allow"). The order and labels TalkBack reads can also be checked
without it: `adb shell uiautomator dump` writes the accessibility tree, in the order that
TalkBack moves through (M04 found headings read after their section's text this way).

## Typing, loading and screenshots

- Type into each form with the phone's own keyboard at least once. `adb shell input text` puts
  the characters into the field without the keyboard, so it hides a keyboard that cannot type
  what the field needs: in M04 the date keyboard had no "/" (S-22 in the M04 report).
- Loading and retry, without stopping anything on the computer: `adb reverse --remove tcp:3000`
  cuts the app off from the API, `adb reverse tcp:3000 tcp:3000` connects it again, then "Try
  again".
- A screenshot (`adb exec-out screencap -p`) shows the whole screen, also another app's
  notification at the top and the keyboard's suggestions, which can hold words typed elsewhere.
  Look at every screenshot before keeping it, delete any that shows something from outside the
  app, and never commit screenshots from the phone.

## When something stops working

| The app says | Usually |
|---|---|
| "We couldn't reach CIMHANS Care…" | The API is not running or is restarting (in watch mode it restarts when it sees file changes, and on Windows it has also restarted without a source change), or `tcp:3000` is no longer forwarded. "Try again" once it is back |
| "Sign-in is not available right now…" | The emulator is not running, or `tcp:9099` is no longer forwarded |
| "The email address or password is not correct." for a seeded person | The emulator was restarted: run the browser-check flow again |

## Stopping

Stop the API and the emulator with Ctrl+C in their terminals. `adb reverse --remove-all` removes
the forwarded ports (unplugging does too). The app can stay installed; uninstall it with
`adb uninstall com.example.cimhans_care.dev` (this removes only the development app).
