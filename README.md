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
> foundation) is done and verified locally. M01-B (Flutter app shell and design system), M02
> (sign-in and accounts) and M03 (role dashboards) are implemented and verified locally against
> the Firebase Auth emulator and in CI: the backend, and the app on the web and on an Android
> phone (M03.5); iOS has not run on a device yet. M03 is conditionally complete. M04 (clinic,
> employee, patient and family management) is conditionally complete: verified locally, on the
> web, on PostgreSQL 17, on an Android phone and in CI, not yet on iOS (`docs/reports/`).
> Before any real use, CIMHANS must take the open decisions in `docs/00-plan-review.md` §5 and
> obtain professional review of privacy, clinical workflows and security
> (`docs/08-milestones.md`).

## What exists today

| Part | State |
|---|---|
| Planning documents (`docs/`) | Plan review, PRD, architecture, schema, API, permissions, UI, structure, milestones, milestone briefs |
| Database (`database/`) | 12 migrations, 56 tables, rules enforced by triggers and constraints; reference and synthetic seeds |
| Backend (`backend/`) | API foundation (configuration checks, deny-by-default access guard, error format, security headers, health endpoints) and M02: Firebase sign-in with roles from the database, staff second factor, consent gate, step-up, rate limits, parent registration, staff invitations, role management, privacy requests, audit log writes, one-time bootstrap command. M03: the clinic's public details, announcements and one dashboard endpoint per account type. M04: employees and the directory, children and patients, guardian verification, parent accounts, clinical access, therapist allocation, My Patients, services, clinic settings, the audit log viewer and export. Automated tests, also on PostgreSQL 17 in CI (results in `docs/reports/`) |
| Contract (`contracts/`) | `openapi.json` generated from the backend; `access-policies.md` lists every route's access policy |
| Flutter app (`apps/cimhans_care/`) | Shell and design system: themes and components, the three role shells (navigation with placeholder pages), router guard, `dev`-only design gallery and API diagnostics. M02: sign-in, parent registration, email verification, password reset, staff invitations, the staff second factor (text message), consents, Settings with sign out and sign out of all devices. M03: the parent home, the therapist's "Today", the admin overview, the support screen and the staff idle lock (web). M04: the clinic management screens for parents, therapists and admins (`docs/06-ui-spec.md` §6.7) |
| API client (`packages/cimhans_api/`) | Generated from the contract |
| Sign-in in the app | Verified on the web against the Auth emulator, also in a real browser (`infrastructure/local/web-check`), and on an Android phone over USB (`docs/operations/android-device-testing.md`); iOS not verified; real sign-in waits for CIMHANS's Firebase projects (D3) |
| Appointments, tasks, messaging, billing | Not started (M05–M08) |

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

Sign-in locally uses the Firebase Auth emulator (no Firebase account or credentials needed):
see [`infrastructure/local/firebase-emulator/README.md`](infrastructure/local/firebase-emulator/README.md).
To check the sign-in flows of the web app in a browser:
[`infrastructure/local/web-check/README.md`](infrastructure/local/web-check/README.md).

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
