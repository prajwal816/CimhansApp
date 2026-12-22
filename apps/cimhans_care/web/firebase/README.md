# Firebase JS SDK, served by the app itself

FlutterFire's web plugins normally download the Firebase JS SDK from `www.gstatic.com` when the
app starts. That request would tell a third party who opens a mental-health clinic's app
(ADR-016), so the app serves the SDK from its own origin instead:

- `13.4.0/firebase-app.js` and `13.4.0/firebase-auth.js` are unmodified copies of the files of
  the same name in the npm package `firebase@13.4.0`, the version `firebase_core_web` 4.3.0
  expects (`supportedFirebaseJsSdkVersion`).
- `web/flutter_bootstrap.js` imports them before Flutter starts and sets `window.firebase_core`
  and `window.firebase_auth`; FlutterFire then downloads nothing. `window.flutterfire_ignore_scripts`
  keeps it from falling back to the CDN if loading fails (sign-in then reports an error).
- `firebase-auth.js` imports `firebase-app.js` by its CDN address; the import map in
  `web/index.html` sends that import to the local copy.
- FlutterFire starts Firebase Auth with `initializeAuth(app, {…, popupRedirectResolver:
  browserPopupRedirectResolver})`. On phones, on iOS and in Safari that resolver prepares itself
  when the app starts, and doing so loads `https://apis.google.com/js/api.js`. The app has no
  pop-up or redirect sign-in, so `flutter_bootstrap.js` wraps the SDK's public `initializeAuth`
  and starts Firebase Auth without a resolver, which is that function's documented default. A
  pop-up or redirect sign-in would then fail with `auth/argument-error`. (Until M02.5 a subclass
  overrode the SDK's private `_shouldInitProactively` instead.)

| File | SHA-256 |
|---|---|
| `13.4.0/firebase-app.js` | `26673f502611bc7b382edfee3230c70954dd5e4982779185c7b6b657b5f69737` |
| `13.4.0/firebase-auth.js` | `9be3b6574c0c46f4a0bfb8d85436c30c89871a8d5a9fbeb0e0137d90a74667e9` |

Source: `https://registry.npmjs.org/firebase/-/firebase-13.4.0.tgz`, integrity
`sha512-4B7M7U7eOF4cEaQgmooXNwCm7zAJEuPs+YJdZaGUCe9AGRuZ7Mo5OQhTzlT60Ncr/f3vQsefsxvzJCFK61GM6w==`
(checked against the registry when the files were copied). `test/tool/web_firebase_sdk_test.dart`
fails when a file changes, when the version here differs from the one FlutterFire expects, when
`index.html` and `flutter_bootstrap.js` name another version or the modules import anything
else, or when FlutterFire no longer starts Auth through `initializeAuth` with the resolver (the
wrapper above would then need another look).

Licence: the Firebase JS SDK is Google LLC's software under the Apache License 2.0 (`"license":
"Apache-2.0"` in the package; the files keep their own copyright notices). `LICENSE` in this folder
is the licence's text, which the licence asks redistributors to pass on; it is the unmodified copy
in the npm package `firebase-admin`. `flutter build web` serves it with the SDK.

What still talks to Google: signing in itself (Firebase Authentication at
`identitytoolkit.googleapis.com` and `securetoken.googleapis.com`; in `dev` the local emulator
instead), the reason the provider exists (ADR-016, decision D3). The SDK also contains code for
flows that load scripts from Google when they are used: pop-up and redirect sign-in (the app
has none) and reCAPTCHA, which Firebase requires for SMS codes on the web outside the emulator
(an open question for the staff second factor, D3). With the Auth emulator, SMS codes use the
SDK's built-in test mode and load nothing.

## Updating (with every FlutterFire upgrade)

1. Find the version: `supportedFirebaseJsSdkVersion` in the resolved `firebase_core_web`
   (the test prints it when it differs).
2. `npm pack firebase@<version>` in an empty folder outside the repository; compare the
   tarball's sha512 with `npm view firebase@<version> dist.integrity`.
3. Copy `package/firebase-app.js` and `package/firebase-auth.js` to `<version>/`, delete the old
   folder, update the version in `index.html` and `flutter_bootstrap.js`, and the hashes here.
4. Run `flutter test test/tool/web_firebase_sdk_test.dart`, then check in a browser (also with a
   phone's user agent) that the app makes no request to `gstatic.com` or `apis.google.com`.
