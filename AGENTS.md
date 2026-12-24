# AGENTS.md — rules for anyone (person or AI agent) changing this repository

CIMHANS Care is a clinic management and therapy coordination platform for CIMHANS (Cognizance
Institute of Mental Health and Neurosciences, Hyderabad): parents, therapists and clinic staff
around each child's care. It will hold children's health information. Work accordingly.

**Status: not production-ready.** Milestone M01-A (database and backend foundation) is done;
M01-B (Flutter shell and design system) and M02 (authentication) are implemented and verified
locally, the app on the web and, since M03.5, on an Android phone (iOS not yet); the M02.5
engineering verification checked them again, also on PostgreSQL 17; M03 (role dashboards) is
conditionally complete: verified on the web, in CI and on an Android phone, not yet on iOS;
M04 (clinic, employee, patient and family management) is conditionally complete: verified
locally on the web and on PostgreSQL 17, on an Android phone (its last fixes by tests only) and in
CI, not yet on iOS (`docs/reports/`); see
`docs/08-milestones.md`. Never describe any part as production-ready, complete or compliant
unless the milestone's acceptance criteria were verified and, for production, the M10 sign-offs
exist.

## 1. Non-negotiable rules

Data and secrets
- Never store API keys, database credentials or passwords in source code, tests, documents,
  prompts, CI files or commit messages. Configuration comes from environment variables; local
  values live in ignored `.env` files; deployed environments use Secret Manager.
- Never put real patient, parent or employee information in the repository, in prompts to
  coding assistants, in development or staging environments, or in screenshots. Use synthetic
  data only: `Sample …` names, `@example.com` addresses, no real phone numbers.
- Do not use the publicly researched company financial figures as sample billing data.

Access control
- Access is enforced by the backend, never only by hiding buttons in the app.
- Every route declares exactly one access policy (`@Public()`, `@AuthenticatedOnly()`,
  `@RequirePermissions(...)`). Routes without one are refused; keep it that way.
- Every patient-scoped request checks the relationship (verified guardian with the right flag;
  active assignment with approved clinical access; supervision; break-glass) and answers `404`
  when it is missing.
- There is no switching between user roles. An account's type never changes.
- Admin accounts never receive clinical content; admin and parent roles never hold clinical
  permissions (the database refuses it).
- Clinical information is accessible only to authorised individuals; reads of restricted
  clinical data and every denied patient-scoped request are audited.

Clinical safety and content
- No automated diagnoses, risk scores or predictions. A task completion count or percentage is
  never presented as a measure of clinical recovery.
- No child is ranked, penalised or compared with other children. No leaderboards, streaks or badges.
- Lock-screen notifications never reveal health or therapy information (push text comes from a
  fixed generic list enforced by the database).
- Employees' personal phone numbers and emails are never shown to parents.
- Messaging is not an emergency service; every conversation and the support screen say so and
  show the urgent-help numbers.

Clinic configuration and brand
- Fees, durations, availability, policies and legal texts come from CIMHANS. Never invent them;
  leave them empty or clearly marked placeholders (`NOT LEGAL TEXT`).
- Real payment processing stays disabled until CIMHANS approves a provider and completes
  onboarding (decision D14).
- Use only the official CIMHANS logo (white symbol and white CIMHANS lettering on black). Never
  redesign it, draw a substitute or use a generic healthcare logo. See `assets/branding/README.md`.

Before production
- Professional review of privacy obligations, clinical workflows, security controls and the
  clinic's existing policies is required before any production use (M09/M10).

## 2. Where things are

| Path | Content |
|---|---|
| `docs/README.md` | Index of all planning documents and the order to read them |
| `docs/00-plan-review.md` | Gaps found in the master plan; **decisions D1–D15** awaiting CIMHANS |
| `docs/01-prd.md` | Requirements (IDs such as `APT-03`), business rules, state machines |
| `docs/02-architecture.md` | Architecture, request pipeline, decision log (ADRs) |
| `docs/03-database-schema.md` | Schema guide; the SQL in `database/migrations/` is authoritative |
| `docs/04-api-spec.md` | API conventions and the endpoint plan |
| `docs/05-permissions.md` | Roles × permissions matrix and relationship rules |
| `docs/06-ui-spec.md` | Design tokens, layouts, screens, accessibility |
| `docs/07-directory-structure.md` | Repository layout |
| `docs/08-milestones.md` | Milestones, acceptance criteria, Git workflow |
| `docs/milestone-briefs/` | Implementation checklists for milestones (written when a milestone starts) |
| `database/` | Migrations and seeds (SQL-first) |
| `backend/` | NestJS API |
| `contracts/openapi.json` | Generated API contract (do not edit) |
| `apps/cimhans_care/`, `packages/cimhans_api/` | Flutter app and generated API client (`apps/cimhans_care/README.md`) |

## 3. How to work

1. Read the milestone's section in `docs/08-milestones.md`, its brief in `docs/milestone-briefs/`
   (if written), and the documents they name, before changing anything.
2. If a requirement is ambiguous or needs a clinic decision (D1–D15), use the documented default
   and list it in your report. Never invent clinic data to fill a gap.
3. Work on the milestone branch (`mNN-<slug>`), never directly on `main`.
4. Make small, reviewable commits. Do not push, open pull requests or change remote settings
   unless the person you work for asks.
5. Verify by running commands and reading their output (§5). Do not start the next milestone
   until the current one's acceptance criteria pass.
6. Finish with a report (§7).

## 4. Conventions

Backend (NestJS 11, TypeScript 5.9, CommonJS; see ADR-009 before upgrading)
- Domain code in `backend/src/modules/<domain>/`; cross-cutting code in `backend/src/core/`.
- Controllers are thin; services hold use cases; relationship checks go through a shared access
  policy service, never ad hoc in controllers.
- Each write runs in one transaction that first sets
  `select set_config('app.actor_user_id', $1, true)` (and `app.change_reason` where relevant).
- SQL is always parameterised. No string concatenation of values into SQL.
- DTOs validate everything (class-validator); unknown fields are refused. Responses are
  role-shaped DTOs, never raw rows.
- Errors are `AppError`s rendered as RFC 9457 problem+json; never return database messages,
  stack traces or submitted values.
- Logs contain ids, never names, contact details, clinical text, tokens or request bodies.
- After changing endpoints or DTOs: `npm run openapi:export` and commit `contracts/openapi.json`;
  after changing routes or their policies also `npm run docs:routes` (`contracts/access-policies.md`;
  `npm test` fails while it is stale).
- After a migration: `npm run db:types` regenerates `src/core/database/schema.generated.ts`.
- Code that needs the person's identity provider goes through the `IdentityProvider` interface;
  tests use the fake one, and `backend/test/emulator` the Firebase Auth emulator.

Database
- New behaviour = a new migration `database/migrations/NNNN_name.sql`. Never edit an applied
  migration (the runner refuses changed checksums). Before the first deployment, 0001–0010 may
  still be corrected; record such edits in the commit message.
- Write PostgreSQL 17 SQL only (PGlite in tests is PostgreSQL 19; CI on PostgreSQL 17 decides).
- Times in `timestamptz` (UTC); clinic dates with `clinic_today()`; money in integer paise.
- Every rule gets an allowed and a refused test in `backend/test/database/`.
- Changing roles or permissions: new migration + `permissions.ts` + `access-catalog.spec.ts` +
  `docs/05-permissions.md`, together.

Flutter (3.50.3)
- Riverpod + go_router; colours, type and spacing only from `lib/core/design_system/`.
- Import Material from `package:material_ui/material_ui.dart`; `package:flutter/material.dart`
  is deprecated (ADR-013).
- Every string in ARB files. Dates and times shown in Asia/Kolkata.
- The API client in `packages/cimhans_api` is generated; never edit it by hand.
- Every run and build gets `--dart-define-from-file=config/<env>.json` (Android also
  `--flavor <env>`). Those files are compiled into the app: never put secrets in them.
- The web app loads nothing from third-party servers: no CDNs, font services or analytics
  (ADR-016).
- Regenerate golden images only for intended visual changes, and look at every changed image.
- Tokens are handled by the Firebase SDK; never store tokens or health data in
  SharedPreferences or browser local storage.

## 5. Commands

Backend (run in `backend/`; Node 24):

```bash
npm ci
cp .env.example .env              # local settings; PGlite database in backend/.local/
npm run db:setup:dev              # migrate + reference seed + synthetic seed (local/test/staging only)
npm run start:dev                 # http://localhost:3000/api/v1/health/live, docs at /api/docs
npm run format:check && npm run lint && npm run typecheck
npm test                          # all tests (PGlite); npm run test:cov for coverage
npm run openapi:check             # contract is current (npm run openapi:export to regenerate)
npm run bootstrap -- --help       # one-time creation of the first super admin and clinical director
```

Firebase Auth emulator (run in `infrastructure/local/firebase-emulator/`; demo project, no
credentials; Java not needed):

```bash
npm ci --ignore-scripts           # once: the Firebase CLI pinned by the lockfile
npm start                         # emulator on 127.0.0.1:9099 for local sign-in
npm run test:backend              # starts the emulator, runs backend/test/emulator, stops it
```

- Stop `start:dev` before running `db:*` scripts: one PGlite folder can be opened by one process.
- Tests on real PostgreSQL 17: start `infrastructure/local/compose.yaml`, then set
  `TEST_DATABASE_URL` (see the comments in that file) and run `npm test`.
- Tests and local database scripts run Node with `--liftoff-only` (ADR-012). If V8 still runs
  out of memory on a small machine, close other programs and keep `VITEST_MAX_WORKERS=1`.

Flutter app (run in `apps/cimhans_care/`; Flutter 3.50.3):

```bash
flutter pub get                                 # also generates lib/l10n/generated/
dart format --output=none --set-exit-if-changed . && flutter analyze
flutter test                                    # unit, widget, accessibility, rule and golden tests
flutter test --update-goldens test/golden       # intended visual changes only; review every image
flutter run -d chrome --dart-define-from-file=config/dev.json   # web on http://localhost:8080
flutter build web --dart-define-from-file=config/dev.json --no-web-resources-cdn
tool/generate_api_client.sh                     # after contracts/openapi.json changes (--check in CI)
dart run tool/check_branding.dart               # fails until the official logo files exist (D1)
```

- On a small machine run `flutter test --concurrency=1`.

Web check (development only; needs the emulator, `start:dev` and the dev web build served on
http://localhost:8080: `infrastructure/local/web-check/README.md`):

```bash
node infrastructure/local/web-check/web-check.mjs   # sign-in flows in a browser; fails on any other server
```

## 6. Tests are part of the work

- Every endpoint: positive and negative authorisation tests (unauthenticated 401, missing
  permission 403, wrong account type, no relationship 404).
- Every database rule: allowed and refused case, asserting the exact SQLSTATE.
- Coverage targets: backend overall ≥ 80 % lines; access-policy and domain code ≥ 90 %.
- Tests use the synthetic fixtures in `backend/test/helpers/`; never real data.

## 7. Report at the end of every task

```
Implemented and verified: <what, with the commands run and their results>
Implemented, not verified: <what and why>
Placeholders / stubs: <what is not real yet>
Decisions assumed (D-numbers) and open questions: <…>
Not production-ready: <what remains before production>
```

Say plainly when something failed or was skipped. Do not summarise a failing test as passing.
