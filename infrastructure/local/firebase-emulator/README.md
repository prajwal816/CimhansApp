# Firebase Auth emulator (development and tests only)

Sign-in for local development and for the backend's emulator tests, without a real Firebase
project. The emulator serves the project `demo-cimhans-care`: `demo-` projects never exist at
Firebase, so nothing here needs credentials, and nothing reaches a real project. The backend
refuses the emulator in staging and production (`backend/src/core/config/env.ts`).

The Firebase CLI is pinned by this folder's `package-lock.json`, so it stays out of the backend's
dependencies. Node 24; Java is not needed for the Auth emulator.

```bash
cd infrastructure/local/firebase-emulator
npm ci --ignore-scripts        # once, and after the lockfile changes
npm start                      # Auth emulator on http://127.0.0.1:9099 until Ctrl+C
npm run test:backend           # starts the emulator, runs backend/test/emulator, stops it
```

- With the emulator running, the API uses it when `backend/.env` has
  `FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099` (as in `backend/.env.example`).
- Email verification links and SMS codes are not sent anywhere: the emulator prints them in its
  output ("To verify the email address …, follow this link", "use the code …").
- Accounts live in memory and are gone when the emulator stops. Use synthetic accounts only
  (`@example.com` addresses; phone numbers such as `+1 555 555 01xx`, a range reserved for
  fiction).
- The Emulator UI is turned off in `firebase.json`, so nothing else is downloaded.
- Behaviour that differs from Firebase, and that the tests account for: tokens are unsigned;
  firebase-admin checks every token against the account's revocation time and disabled flag,
  which the API does not ask Firebase for in production (it compares the sign-in time with
  `users.tokens_valid_after`); revoked refresh tokens still work.
