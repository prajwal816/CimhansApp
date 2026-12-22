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

- **No secrets here.** Everything in these files is compiled into the app and readable by anyone
  who has it. Keys and passwords belong on the server (Secret Manager), never in the app.
- `staging` and `prod` point to `.invalid` placeholder addresses until hosting is decided
  (decision D2 in `docs/00-plan-review.md`). Builds for them cannot reach any server until then.
- `dev` expects the backend on `http://localhost:3000` (`npm run start:dev` in `backend/`). Its
  CORS allow-list contains `http://localhost:8080`, the port that `web_dev_config.yaml` gives
  `flutter run -d chrome --dart-define-from-file=config/dev.json`.
  The Android emulator reaches the computer at `10.0.2.2`: copy `dev.json` to an ignored
  `dev.local.json` with `http://10.0.2.2:3000` for that. Only the `dev` flavor may use plain
  HTTP, and only to `localhost` and `10.0.2.2`.
- Android also has product flavors `dev`, `staging` and `prod` (different application ids, so
  the three can be installed side by side): add `--flavor <environment>` on Android. The app
  refuses to start when the flavor and `CIMHANS_ENV` name different environments.
