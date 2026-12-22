# cimhans_api

Dart client for the CIMHANS Care API, **generated** from [`contracts/openapi.json`](../../contracts/openapi.json)
by [swagger_parser](https://pub.dev/packages/swagger_parser) (standalone Dio client, plain models,
no build step). Used by the Flutter app in `apps/cimhans_care`.

- `lib/src/generated/` is generated: **never edit it by hand.** Change the backend, export the
  contract (`npm run openapi:export` in `backend/`), then regenerate:

  ```bash
  apps/cimhans_care/tool/generate_api_client.sh      # macOS / Linux / Git Bash
  apps/cimhans_care/tool/generate_api_client.ps1     # Windows PowerShell
  ```

- CI runs `dart run swagger_parser --check`, which fails when the committed client does not match
  the contract.
- `pubspec.yaml`, `swagger_parser.yaml`, `analysis_options.yaml` and `lib/cimhans_api.dart` are the
  package's fixed frame and are edited normally.
- Request paths include the `/api/v1` prefix, so the Dio `baseUrl` is the API origin only
  (for example `http://localhost:3000`).
