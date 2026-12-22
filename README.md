# CIMHANS Care

A clinic management and therapy coordination platform for **CIMHANS** (Cognizance Institute of
Mental Health and Neurosciences, Hyderabad). Parents, therapists and clinic staff work around
each child's care: appointments, home activities between sessions, professional feedback,
progress reports and secure messages, with clinic administration in the same system.

- **One Flutter app** for Android, iOS and web, with separate parent, therapist and admin
  experiences chosen by the server after sign-in.
- **NestJS API** and **PostgreSQL**, with access rules enforced on the server and again in the
  database.

> **Status: in development, not production-ready.** Milestone M01-A (database and backend
> foundation) is done and verified locally. M01-B (Flutter app shell and design system) is
> implemented and verified locally for web; its Android and iOS builds are not verified yet.
> Before any real use, CIMHANS must take the open decisions in `docs/00-plan-review.md` §5 and
> obtain professional review of privacy, clinical workflows and security
> (`docs/08-milestones.md`).

## What exists today

| Part | State |
|---|---|
| Planning documents (`docs/`) | Plan review, PRD, architecture, schema, API, permissions, UI, structure, milestones, milestone briefs |
| Database (`database/`) | 9 migrations, 55 tables, rules enforced by triggers and constraints; reference and synthetic seeds |
| Backend (`backend/`) | API foundation: configuration checks, deny-by-default access guard, error format, security headers, health endpoints; 129 automated tests |
| Contract (`contracts/openapi.json`) | Generated from the backend |
| Flutter app (`apps/cimhans_care/`) | Shell and design system: themes and components, the three role shells (navigation with placeholder pages), router guard, `dev`-only design gallery and API diagnostics; no sign-in yet |
| API client (`packages/cimhans_api/`) | Generated from the contract |
| Sign-in, patients, appointments, tasks, messaging, billing | Not started (M02–M08) |

## Run the backend locally

Requires Node.js 24. No database installation is needed: local development uses PGlite
(PostgreSQL in WebAssembly) stored in `backend/.local/`.

```bash
cd backend
npm ci
cp .env.example .env
npm run db:setup:dev   # creates the schema and loads synthetic demonstration data
npm run start:dev      # then open http://localhost:3000/api/v1/health/ready
npm test
```

All data loaded locally is fictional. Never load real patient information into development or
staging environments.

## Run the app locally

Requires Flutter 3.50.3. Details, tests and release builds:
[`apps/cimhans_care/README.md`](apps/cimhans_care/README.md).

```bash
cd apps/cimhans_care
flutter pub get
flutter run -d chrome --dart-define-from-file=config/dev.json   # http://localhost:8080
flutter test
```

## Documents

Start with [`docs/README.md`](docs/README.md). People and AI agents changing the code must follow
[`AGENTS.md`](AGENTS.md).

## Decisions needed from CIMHANS

The logo files (D1), hosting (D2), sign-in provider (D3), booking policy (D4), service durations
and fees (D5) and ten more items are listed with proposed defaults in
[`docs/00-plan-review.md`](docs/00-plan-review.md) §5.
