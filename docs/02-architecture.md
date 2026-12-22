# 02 · System architecture

This document describes how CIMHANS Care is built and deployed, and records the main technical
decisions (§12). Requirement IDs refer to `01-prd.md`.

## 1. Principles

1. **The server decides.** Every authorisation decision happens in the API. Hiding a button in the
   app is a usability choice, never a security control.
2. **The database guards invariants.** Rules that must never break (no double booking, account type
   never changes, append-only audit, signed notes immutable, clinical permissions never granted to
   admin roles) are enforced by PostgreSQL constraints and triggers, not only by code.
3. **One of everything.** One Flutter codebase, one API (modular monolith), one database. Split only
   when there is evidence it is needed.
4. **Least data.** Collect, return and log the minimum. Responses are shaped per role.
5. **Synthetic data everywhere except production.**

## 2. Context

```mermaid
flowchart LR
  parent([Parent / guardian])
  therapist([Therapist])
  admin([Clinic admin / front desk])
  app[CIMHANS Care app<br/>Android · iOS · Web]
  api[CIMHANS Care API]
  auth[(Firebase Authentication<br/>Identity Platform)]
  fcm[(Firebase Cloud Messaging<br/>+ APNs)]
  email[(Transactional email)]
  meet[(Video platform<br/>links only)]

  parent --> app
  therapist --> app
  admin --> app
  app -- sign-in / MFA --> auth
  app -- HTTPS + ID token --> api
  api -- verify tokens, revoke sessions --> auth
  api -- push --> fcm --> app
  api -- email --> email
  therapist -. pastes meeting link .-> api
  parent -. opens link .-> meet
```

## 3. Containers

```mermaid
flowchart TB
  subgraph Clients["Flutter app (one codebase)"]
    android[Android build]
    ios[iOS build]
    web[Web build<br/>Firebase Hosting / CDN]
  end

  subgraph GCP["Google Cloud · asia-south1 (Mumbai)"]
    apiSvc["API service (Cloud Run)<br/>NestJS modular monolith"]
    worker["Worker service (Cloud Run)<br/>same codebase, pg-boss jobs"]
    sql[("Cloud SQL for PostgreSQL 17<br/>HA + point-in-time recovery")]
    gcs[("Cloud Storage<br/>private bucket, signed URLs")]
    secrets[(Secret Manager)]
    logs[(Cloud Logging · Error Reporting<br/>no personal data)]
  end

  firebase[(Firebase Auth · FCM · App Check)]

  android & ios & web -- "HTTPS /api/v1" --> apiSvc
  android & ios & web -- "sign-in" --> firebase
  android & ios & web -- "signed URL upload/download" --> gcs
  apiSvc --> sql
  worker --> sql
  apiSvc --> gcs
  apiSvc --> firebase
  worker --> firebase
  apiSvc & worker --> secrets
  apiSvc & worker --> logs
```

- **API service** — handles HTTP requests. Stateless; scales horizontally.
- **Worker service** — the same codebase started with a different entry point. Runs background
  jobs from a PostgreSQL-backed queue (pg-boss): hold expiry, reminders, overdue occurrences,
  notification fan-out, attachment scanning hand-off, orphaned-upload cleanup.
- **Hosting** (decision D2): Google Cloud `asia-south1`. Equivalent services exist on other clouds;
  only M10 depends on this choice.

## 4. Backend (NestJS modular monolith)

### 4.1 Modules

```
backend/src/
├── main.ts               entry point (loads config, creates the app with bodyParser: false)
├── app.module.ts         AppModule.forRoot(config): global guard, validation pipe, error filter
├── configure-app.ts      HTTP setup shared by server, tests and contract export
├── openapi.ts            OpenAPI document (operation ids = client method names)
├── cli/                  db-migrate, db-seed, export-openapi
├── core/                 cross-cutting infrastructure (no business rules)
│   ├── auth/             access decorators, global AccessGuard, authenticator, permission keys
│   ├── config/           environment schema (zod), typed configuration
│   ├── database/         Database interface (pg pool or PGlite), SQL file runner, seeding
│   ├── errors/           problem+json filter, database-error mapping, validation pipe
│   ├── http/             request ids, no-store, access log, body-parser errors
│   └── logging/          logger setup and redaction
├── modules/              one folder per business domain
│   └── health/           M01; planned: auth/ users/ consents/ parents/ patients/ employees/
│                         therapists/ directory/ catalog/ scheduling/ appointments/ therapy-plans/
│                         tasks/ clinical-notes/ reports/ files/ messaging/ notifications/
│                         escalations/ announcements/ billing/ analytics/ permissions/ audit/
│                         clinic-settings/ privacy-requests/
└── worker/               job definitions and the worker entry point (M05+)
```

Each domain module owns its controllers (one per role surface, e.g. `ParentAppointmentsController`,
`AdminAppointmentsController`), services, repositories (Kysely queries) and DTOs. Modules talk to
each other through exported services, never by querying another module's tables directly.

### 4.2 Request pipeline

```mermaid
sequenceDiagram
  participant C as App
  participant G as Guards
  participant H as Controller
  participant S as Service
  participant P as AccessPolicy
  participant DB as PostgreSQL
  C->>G: HTTPS + Authorization: Bearer <Firebase ID token>
  G->>G: Rate limit (throttler)
  G->>G: Verify token (signature, audience, expiry, App Check)
  G->>DB: Load user: status, account type, roles, tokens_valid_after
  G->>G: Reject if not active / token issued before tokens_valid_after
  G->>G: Check required permissions (@RequirePermissions)
  G->>H: request.user = AuthenticatedUser
  H->>H: Validate DTO (whitelist, reject unknown fields)
  H->>S: call use case
  S->>P: can(user, action, patientId)?
  P->>DB: verified guardian link / active assignment / break-glass
  P-->>S: allow or deny (deny → 404 for existence-hiding, 403 otherwise)
  S->>DB: transaction: SET LOCAL app.actor_user_id; queries
  S->>DB: audit_logs insert (sensitive reads and all writes)
  S-->>H: role-shaped DTO
  H-->>C: 2xx JSON or application/problem+json
```

- **Deny by default.** A global guard rejects every route unless it is marked `@Public()` or the
  request is authenticated. M01 ships this guard in "deny everything" form; M02 adds verification.
- **Permissions** (role-based) are checked by a guard from `@RequirePermissions(...)` metadata.
- **Relationships** (which patient) are checked by `AccessPolicy` inside services, because they
  depend on data. Every patient-scoped query goes through it.
- **Existence hiding.** When a parent or therapist asks for a patient they are not linked to, the
  API answers `404 Not Found`, not `403`, so IDs cannot be probed.
- **Audit.** All writes, every read of restricted clinical data and every denied access to a
  patient-scoped resource are written to `audit_logs`.
- **Actor tracking.** Each transaction sets `app.actor_user_id`, which database triggers use (e.g.
  appointment status history).

### 4.3 Data access

- **SQL-first migrations** in `database/migrations/NNNN_name.sql`, applied in order by
  `backend/src/core/database/sql-file-runner.ts`. Each file runs in its own transaction under an
  advisory lock; applied files are recorded with a SHA-256 checksum (line endings normalised) and
  **an applied migration may never be edited** — the runner refuses to continue if one changes.
- **Kysely** query builder (added in M02) with types generated from the database schema
  (`kysely-codegen`) — no hand-written SQL string concatenation, no ORM.
- **Seeds**: `database/seed/reference/` (clinic reference data, applied in every environment) and
  `database/seed/dev/` (synthetic people and records; refused when `APP_ENV=production`).
- **Tests** run against PGlite (PostgreSQL compiled to WebAssembly, in-process) by default and
  against real PostgreSQL 17 in CI (`TEST_DATABASE_URL`). PGlite allows one connection, so tests
  of concurrent requests (double booking under load, M05) run only on PostgreSQL.
- **Version policy.** Production targets PostgreSQL 17. PGlite 0.6.3 is PostgreSQL 19, so SQL that
  passes locally can still use something 17 lacks: use only PostgreSQL 17 features, and treat the
  CI job on PostgreSQL 17 as the authority.

### 4.4 API conventions

| Topic | Convention |
|---|---|
| Base path | `/api/v1` |
| Format | JSON, camelCase fields, ISO 8601 timestamps with offset (`2026-12-21T10:00:00+05:30`) |
| IDs | UUIDs; patients also have a human-readable number `CIM-YYYY-NNNNNN` |
| Money | Integer paise (`feePaise: 150000` = ₹1,500.00) |
| Pagination | Cursor: `?limit=20&cursor=…` → `{ items, nextCursor }` |
| Errors | RFC 9457 `application/problem+json`: `type`, `title`, `status`, `detail`, `instance`, plus `code` and `requestId` |
| Concurrency | Editable records return `ETag: "<version>"`; updates send `If-Match`; a mismatch → `412 precondition_failed`, a missing `If-Match` where required → `428 precondition_required` |
| Retries | `Idempotency-Key` header on bookings, submissions and messages; the stored response is replayed for 24 h |
| Contract | `@nestjs/swagger` → `contracts/openapi.json` (committed; CI checks it is current) |

### 4.5 Background jobs (pg-boss, worker service)

| Job | Schedule | Effect |
|---|---|---|
| `appointments.expire-holds` | every minute | `pending` past `hold_expires_at` → `cancelled` (`hold_expired`), notify requester |
| `appointments.reminders` | every 5 minutes | Reminder notifications at configured offsets (default 24 h, 2 h) |
| `tasks.mark-overdue` | every 15 minutes | `assigned` occurrences past `due_at` → `overdue`, one gentle reminder |
| `notifications.deliver` | on enqueue | Push (generic text) and email per preferences; record `push_status` |
| `files.scan` | on upload complete | Malware scan + metadata strip; `available` or `rejected` |
| `files.cleanup-orphans` | hourly | Delete uploads never attached after 24 h |
| `idempotency.cleanup` | daily | Delete expired idempotency keys |

Jobs are idempotent and safe to retry.

## 5. Client (Flutter, one codebase)

```
apps/cimhans_care/lib/
├── main.dart · app.dart
├── core/      config (dev/staging/prod), design system, routing, auth session, API client, l10n
└── features/
    ├── auth/        splash, welcome, sign in, register, verify, MFA, accept invitation, consent
    ├── parent/      home, children, tasks, appointments, care team, progress, billing, support
    ├── therapist/   dashboard, patients, plans, tasks, submissions, notes, reports, availability
    ├── admin/       dashboard, patients, parents, employees, allocation, appointments, services, …
    └── shared/      directory, messages, notifications, settings
```

- **State and navigation:** Riverpod + go_router. After sign-in the router loads `/me` and
  redirects to `/parent`, `/therapist` or `/admin`. Routes of another account type redirect to the
  user's own home; the server rejects them regardless.
- **Responsive shells:** bottom navigation on phones, navigation rail on tablets, side navigation on
  desktop widths (breakpoints in `06-ui-spec.md`).
- **API client:** generated from `contracts/openapi.json` into `packages/cimhans_api` with
  `swagger_parser` (Dio client, plain Dart models, no `build_runner`; ADR-014). Generated code is
  never edited by hand; `tool/generate_api_client.* --check` fails when it is out of date.
- **Material widgets** come from `package:material_ui` (ADR-013); `package:flutter/material.dart`
  is deprecated since Flutter 3.47.
- **Configuration:** every build, run and test on a device receives
  `--dart-define-from-file=config/<env>.json` (`dev`, `staging`, `prod`; no secrets). Android
  builds also take `--flavor <env>`, and the app refuses to start when the flavor and the
  configuration name different environments. The design gallery and diagnostics screen are
  compiled only into `dev` builds (`kDevToolsCompiledIn`, a compile-time constant).
- **Web:** loads nothing from third-party servers (ADR-016): CanvasKit and fonts come from the
  app's own origin.
- **Tokens:** the Firebase SDK manages tokens (Keychain/Keystore on mobile; the SDK's storage on
  web). The app never writes tokens to SharedPreferences or browser localStorage itself.
- **Errors and offline:** reads show cached data where already loaded and a retry banner; writes are
  never queued offline in v1 (avoids conflicting clinical records); retries reuse the same
  `Idempotency-Key`.
- **Localisation:** `flutter gen-l10n` with ARB files; English first; no hard-coded strings.

## 6. Authentication and sessions

| Flow | Steps |
|---|---|
| Parent registration | Firebase email/password sign-up → email verification → `POST /auth/register-parent` creates `users` + `parent_profiles` and consent records → phone OTP linked before first booking. |
| Staff invitation | Admin creates employee profile → `POST /admin/invitations` (single-use token, hashed in DB, 72 h) → email link → staff signs up with that email → `POST /auth/accept-invitation` → MFA enrolment required → role granted. |
| Bootstrap | One-time CLI creates the first super admin and clinical director (audited); refuses to run if any admin exists. |
| Every request | Verify Firebase ID token; load user; reject if status ≠ `active` or token `iat` < `tokens_valid_after`; staff without MFA are rejected outside enrolment endpoints. |
| Sign out everywhere | Revoke Firebase refresh tokens + set `tokens_valid_after = now()`. |
| Deactivation | Status → `deactivated`, refresh tokens revoked, `tokens_valid_after = now()`. |
| Step-up | Sensitive admin endpoints require `auth_time` within 5 minutes. |
| Abuse | Rate limiting; Firebase App Check; SMS region policy limited to India for OTPs. |

Roles and permissions are read from PostgreSQL on each request (cached ≤ 60 s per user and
invalidated on change), never from token claims.

## 7. Authorisation model

Three layers, all server-side (details and full matrix in `05-permissions.md`):

1. **Account type** (`parent`, `therapist`, `admin`) — immutable, chosen at creation.
2. **Roles → permissions** — e.g. `front_desk` has `appointments.manage_all`. Database triggers
   guarantee a role's permissions are allowed for its account type and that users only receive
   roles of their own account type.
3. **Relationships** — parents: verified, currently valid guardian link with the needed flag
   (`can_book`, `can_view_clinical_reports`, `can_message`, `can_manage_billing`); therapists: active
   assignment **and** approved clinical access; supervisors: plans/reports of their supervisees;
   clinical director: break-glass session.

**Data classification** decides what a role may ever see:

| Class | Examples | Parent | Therapist | Admin |
|---|---|---|---|---|
| Public | Clinic hours, services, approved directory profiles | ✓ | ✓ | ✓ |
| Administrative | Patient name/DOB/number, guardians, appointments, invoices | Own children | Assigned patients | ✓ |
| Clinical-shared | Released reports, parent-visible goals, tasks and feedback | Verified + flag | Assigned | ✗ (aggregates only) |
| Clinical-restricted | Clinical notes, draft reports, assessments, internal observations | ✗ | Author / care team | ✗ |

## 8. Files

```mermaid
sequenceDiagram
  participant C as App
  participant A as API
  participant S as Cloud Storage
  participant W as Worker
  C->>A: POST /files/uploads {purpose, contentType, byteSize, patientId?}
  A->>A: authorise purpose + patient; check type/size allow-list
  A->>A: insert attachments (pending_upload)
  A-->>C: {attachmentId, uploadUrl (signed PUT, 5 min)}
  C->>S: PUT file
  C->>A: POST /files/{id}/complete
  A->>W: enqueue files.scan
  W->>S: scan for malware, strip metadata (EXIF/GPS)
  W->>A: status → available | rejected
  C->>A: link attachmentId when creating the submission/message
  C->>A: GET /files/{id}/download-url
  A->>A: authorise via the owning record
  A-->>C: signed GET URL (≤ 5 min)
```

Objects are never public. The storage key contains no names or patient numbers.

## 9. Notifications

1. A domain event (e.g. task assigned) writes `notifications` rows for each recipient with
   in-app `title`/`body` and lock-screen-safe `push_title`/`push_body` (defaults
   "CIMHANS Care" / "You have a new update.").
2. `notifications.deliver` sends push via FCM with only the generic text and the notification ID;
   the app fetches details after the user is signed in.
3. Email (where enabled) contains no clinical content, only a prompt to open the app.

## 10. Environments and configuration

| Environment | Data | Firebase project | Notes |
|---|---|---|---|
| local | synthetic seed | emulator suite | `infrastructure/local/compose.yaml` runs PostgreSQL |
| test (CI) | synthetic, per test run | emulator | PGlite + real PostgreSQL service container |
| staging | synthetic seed only | separate staging project | Never receives copies of production data |
| production | real | separate production project | No synthetic seed path; restricted operator access |

Configuration comes from environment variables validated at start-up (`backend/src/core/config/env.ts`);
the API refuses to start with invalid or unsafe settings (e.g. wildcard CORS in production).
Secrets live in Secret Manager in cloud environments and in an untracked `.env` locally.

## 11. Security controls (plan §19)

| Requirement | Control |
|---|---|
| Secure authentication | Managed provider, MFA for staff, App Check, rate limits |
| Role-based + relationship-based access | Permission guard + `AccessPolicy`; database triggers on roles |
| Encryption in transit / at rest | TLS; Cloud SQL and Cloud Storage encryption; optional CMEK |
| Protected documents | Private bucket, short-lived signed URLs after authorisation, scanning |
| Input validation | DTO whitelisting, length limits, database CHECK constraints |
| Rate limiting | Global throttler; stricter limits on auth, booking and upload endpoints |
| Sessions | Firebase tokens; `tokens_valid_after`; idle lock for staff web sessions |
| Secrets | Secret Manager; `.env` untracked; no secrets in code or prompts |
| Audit logging | Append-only `audit_logs` (database-enforced); audit viewer itself audited |
| Backup and recovery | Cloud SQL PITR; bucket versioning; restore drills |
| Guardian verification | `guardian_relationships` workflow with verifier and method recorded |
| Consent | Versioned `consent_documents`, append-only `consent_records` |
| Retention and deletion | `privacy_requests` workflow; configurable retention |
| Clinical vs administrative separation | Data classification; admin roles cannot hold clinical permissions |
| Unauthorised record access | Existence-hiding 404s, audit of denials, alerting on spikes |

## 12. Decision log

| ID | Decision | Status | Reason |
|---|---|---|---|
| ADR-001 | Modular monolith (API + worker from one codebase) | Accepted | Clinic scale; simpler security review and operations than microservices. |
| ADR-002 | One Flutter app for Android, iOS and web with role shells | Accepted | Removes duplication between mobile, web and admin apps (plan §20). |
| ADR-003 | SQL-first migrations + Kysely | Accepted | Constraints/triggers are core safety features; keep them explicit. |
| ADR-004 | Firebase Authentication / Identity Platform; roles in PostgreSQL | Proposed (D3) | Managed MFA, OTP, App Check; same project as FCM; instant role changes. |
| ADR-005 | Google Cloud `asia-south1` | Proposed (D2) | Data in India; one vendor with Firebase. |
| ADR-006 | pg-boss for background jobs | Accepted | No extra infrastructure; transactional with business data. |
| ADR-007 | OpenAPI contract → generated Dart client | Accepted | One source of truth for request/response shapes. |
| ADR-008 | Pending booking requests hold their slot | Proposed (D4) | Prevents two families being promised the same time. |
| ADR-009 | NestJS 11 + TypeScript 5.9 (CommonJS) at project start | Accepted | NestJS 12 is ESM-only and TypeScript 7 is a new compiler; upgrade in M09 with full test coverage. |
| ADR-010 | Tests on PGlite by default, real PostgreSQL in CI | Accepted | Fast local tests without Docker; production parity in CI. PGlite is PostgreSQL 19 while production is 17: the CI job on 17 decides (§4.3). |
| ADR-011 | Vitest + SWC instead of Jest | Accepted | Jest could not load PGlite's WebAssembly (dynamic import needs `--experimental-vm-modules`, which then ran out of memory). Vitest runs test files in worker threads (`pool: 'threads'`, 1 worker locally, 2 in CI); SWC emits the decorator metadata Nest needs. |
| ADR-012 | Node runs with `--liftoff-only` for tests and local database scripts | Accepted | V8 otherwise compiles PGlite's WebAssembly with its optimising compiler in many parallel jobs, which crashed on a development machine low on memory. Liftoff alone uses far less memory; no effect when PostgreSQL is used. Production `npm start` does not use the flag. |
| ADR-013 | Material widgets from `package:material_ui` | Accepted | Flutter 3.47 moved Material out of the SDK and deprecated `package:flutter/material.dart`; the package re-exports the widgets library, and the generated localisations already use it. |
| ADR-014 | `swagger_parser` (Dio, plain Dart models) generates the API client | Accepted | Pure Dart, no `build_runner` (slow and memory-hungry), output compared byte for byte by `--check` in CI. Its output is formatted by the generator; it is never run through `dart format`. |
| ADR-015 | Golden images compared only on the operating system that produced them; real fonts only in golden tests | Accepted | Text rasterisation differs between Windows, macOS and Linux, so committed goldens (made on Windows, `test/golden/goldens/GOLDEN_PLATFORM`) are pixel-compared there and only rendered elsewhere (layout errors still fail). Other tests keep Flutter's box-glyph test font: it gives the contrast guideline exact colours, which anti-aliased real glyphs do not. |
| ADR-016 | The web app makes no requests to third parties | Accepted | A request to a font or script CDN tells that server who opens a mental-health clinic's app. CanvasKit is bundled (`--no-web-resources-cdn`), the engine's font fallback points at the app's own origin (`web/flutter_bootstrap.js`), and its last-resort "Roboto" family is mapped to the bundled Noto Sans. Verified in a browser: every request went to the app's origin or the API. |
