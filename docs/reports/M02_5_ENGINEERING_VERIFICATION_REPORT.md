# M02.5 · Engineering verification report

| | |
|---|---|
| Project | CIMHANS Care (clinic management and therapy coordination for CIMHANS, Hyderabad) |
| Checkpoint | M02.5: audit, verification and hardening between M02 (authentication) and M03 (dashboards) |
| Date | 2026-12-22 |
| Branch | `m02-5-engineering-verification`, from `m02-authentication` (`ca80e24`) |
| Machine | Windows 11, Git Bash and PowerShell; Node 24.14.1; Flutter 3.50.3; Docker Desktop 29.6.2; about 5 GB free memory |
| Status | **Not production-ready.** Nothing in this report is a statement of legal or regulatory compliance. |

All data used in this work is synthetic (`Sample …` names, `@example.com` addresses, 555-01xx
numbers). No real Firebase project, cloud resource or credential was used or created.

Terms used for evidence, from weakest to strongest: **code** (written and reviewed),
**compiled** (analyzer, type checker, build), **automated tests** (PGlite or fakes),
**PostgreSQL 17** (a real PostgreSQL 17.12 server, local Docker), **emulator** (Firebase Auth
emulator with real ID tokens), **browser** (the web build in headless Chrome against the emulator
and the API), **real device** (none), **production** (none).

---

## A. Executive summary

M02's claims held up under re-verification, with corrections:

- **PostgreSQL 17 verified locally for the first time.** The whole backend suite passed on
  PostgreSQL 17.12 (238 passed, 9 skipped emulator tests), as did the emulator suite (9/9).
  Migrations and seeds apply to an empty database and are idempotent; the migrated catalogs of
  PGlite and PostgreSQL 17 are identical except for two explained version differences. New tests
  that only a real server can run (pooled connections, concurrent migration runners, concurrent
  invitation acceptance) pass, and mutation checks show they catch the faults they target.
- **Corrections, each with a regression test or check:** coverage targets of AGENTS.md are now
  enforced by the test runner; the web start-up no longer overrides a private Firebase SDK method;
  the local PostgreSQL port is configurable; Dependabot covers the emulator's Firebase CLI; the CI
  emulator job runs on PostgreSQL 17 (not yet executed: no remote).
- **Completed M02 requirement:** parents can now add and remove the optional text-message second
  factor in Settings (AUTH-04), verified in widget tests and in a browser against the emulator.
- **Browser verification extended** from 3 to 8 flows: invitation acceptance with a real
  admin-created invitation, consent review, password reset, parents' second factor, API
  unreachable, deactivated account. All 8 passed; the app contacted only itself, the API and the
  emulator.
- **Open items that do not block M03:** Android and iOS have never been built (no Android SDK, no
  macOS); the second factor outside the emulator (reCAPTCHA on the web, TOTP, App Check) needs
  CIMHANS decisions (ADR-020); remote CI has never run (no remote); the official logo files are
  missing (D1); the privacy-request screen (AUTH-13) is not built; PostgreSQL's error log would
  write row contents in production unless configured (finding F-06).

**Recommendation: CONDITIONAL GO FOR M03** (section M).

## B. Repository status

| Item | State |
|---|---|
| Branches | `main` (`00a04c3`) → `m01-foundations` → `m01b-flutter-shell` → `m02-authentication` (`ca80e24`) → `m02-5-engineering-verification`. Nothing merged into `main`; no branch deleted; no history rewritten. |
| M02.5 commits | `08764aa` infra: configurable local PostgreSQL port · `23b7e15` test: PostgreSQL 17 checks · `6f75e0e` test: invitation acceptance with real emulator tokens · `6bc3b09` backend: coverage targets enforced · `3217f2c` app: public `initializeAuth` instead of a private SDK override · `c587ac9` tools: web check, 7 flows · `5c06c23` ci: Dependabot for the emulator's Firebase CLI · `fa5a4c1` app: parents' optional second factor · `d04532b` ci: emulator job on PostgreSQL 17 · then the commit with this report and the documentation updates |
| Hashes | Quoted as published. Before the first push (pre-M03) the author email of all commits was changed to the GitHub no-reply address with the owner's approval; content and dates are unchanged, so every hash differs from the one first recorded. |
| Working tree | Clean apart from the untracked `response.md` (the user's assessment file, left untouched). |
| Remote | **None.** Nothing was pushed, published or uploaded. |
| Secrets | Tracked files (489) and all history scanned for private keys, Google API keys, GitHub/AWS/Slack/Stripe tokens and service-account JSON: no hits. No `.env`, key, `google-services.json` or `GoogleService-Info.plist` file is tracked or ever was. |
| Local-only artefacts of this checkpoint | `infrastructure/local/.env` (random local password), the Docker volume `cimhans-care-local_pgdata`, background servers: all removed at the end of the session (section N lists the commands). |

### Private repository and backup plan (§4; nothing done without authorisation)

There is no copy of this repository off the development machine. Proposal:

1. **Owner:** a private repository in an organisation account that CIMHANS controls (not a
   personal account), with two-factor authentication required for members.
2. **Settings:** `main` protected (pull request and the CI jobs `backend`, `backend-postgres`,
   `backend-auth-emulator`, `flutter` required; no force-push; no deletion); secret scanning with
   push protection; Dependabot alerts (the `dependabot.yml` already exists).
3. **First push (by the user, or by an agent only on explicit instruction):**
   `git remote add origin <private URL>`, then
   `git push -u origin main m01-foundations m01b-flutter-shell m02-authentication m02-5-engineering-verification`.
   The first CI run then gives A11, B8 and C11 their evidence.
4. **Backup until then, and afterwards weekly:** `git bundle create <encrypted drive>\cimhans-care-<date>.bundle --all`
   and `git bundle verify <file>`. A bundle holds committed history only: ignored files (`.env`,
   `backend/.local/` PGlite data) are never in it.

## C. M01-A traceability (backend and database foundation)

| ID | Expected behaviour | Implementation | Source | Test | Evidence in M02.5 | Status | Remaining | Milestone |
|---|---|---|---|---|---|---|---|---|
| A1 | Migrations apply to an empty database; re-running applies nothing; changed applied files refused | SQL-first runner with checksums, one transaction and an advisory lock per file | `backend/src/core/database/sql-file-runner.ts`, `database/migrations/` | `sql-file-runner.spec.ts`, `schema.spec.ts`, new `postgres-server.spec.ts` (two runners at once) | PostgreSQL 17.12: `db:setup:dev` on an empty database applied 10 migrations, 1 reference seed, 2 dev seeds; second run applied 0; concurrent runners apply each file once | IMPLEMENTED AND VERIFIED (PGlite, PostgreSQL 17) | CI run | M01-A |
| A2 | Every schema rule has an allowed and a refused test | Constraints, triggers, functions | `database/migrations/` | `test/database/*.spec.ts` | All passed on PostgreSQL 17.12 with the exact SQLSTATEs; server log shows the refused statements | IMPLEMENTED AND VERIFIED | — | M01-A |
| A3 | No overlapping active appointments | Exclusion constraints (`btree_gist`) | migrations | `scheduling.spec.ts` | Passed on PGlite and PostgreSQL 17 | IMPLEMENTED AND VERIFIED | — | M01-A |
| A4 | Admin and parent roles never hold clinical permissions | Database checks, `permissions.ts` | migrations 0009, `backend/src/core/auth/permissions.ts` | `access-catalog.spec.ts`, `identity.spec.ts` | Passed on both | IMPLEMENTED AND VERIFIED | — | M01-A |
| A5 | Seeds invent no durations or fees; synthetic data refused in production | Seed guards | `database/` seeds | `seeds.spec.ts` | Passed on both | IMPLEMENTED AND VERIFIED | — | M01-A |
| A6 | Routes without an access policy are refused | Global access guard | `backend/src/core/auth/` | `http.spec.ts`, `routes.spec.ts` | Passed; `contracts/access-policies.md` current | IMPLEMENTED AND VERIFIED | — | M01-A |
| A7 | problem+json errors without internal details; `no-store`, security headers | Exception filter, headers | `backend/src/core/errors/`, `backend/src/core/http/` | `http.spec.ts` | Passed | IMPLEMENTED AND VERIFIED | — | M01-A |
| A8 | Configuration refuses unsafe production settings, never prints values | Config validation | `backend/src/core/config/` | `env.spec.ts` | Passed | IMPLEMENTED AND VERIFIED | — | M01-A |
| A9 | Contract committed and current | OpenAPI export | `contracts/openapi.json` | `npm run openapi:check` | Exit 0, "up to date" | IMPLEMENTED AND VERIFIED | — | M01-A |
| A10 | Lint, format, typecheck, build clean; coverage ≥ 80 % lines | Tooling | `backend/` | `lint`, `format:check`, `typecheck`, `test:cov` | All exit 0; 93.37 % lines; thresholds now enforced (F-01) | IMPLEMENTED AND VERIFIED | — | M01-A |
| A11 | The same tests pass on PostgreSQL 17 | CI job `backend-postgres` | `.github/workflows/ci.yml` | whole suite | **Local** PostgreSQL 17.12: 238 passed, 9 skipped (emulator tests), exit 0 | IMPLEMENTED BUT PARTIALLY VERIFIED | First CI run (no remote) | M01-A |

## D. M01-B traceability (Flutter shell and design system)

| ID | Expected behaviour | Implementation | Source | Test | Evidence in M02.5 | Status | Remaining | Milestone |
|---|---|---|---|---|---|---|---|---|
| B1 | Builds for Android, iOS and web in `dev`, `staging`, `prod` | Config files, Android flavors, iOS schemes | `apps/cimhans_care/config/`, `android/`, `ios/` | CI jobs `flutter`, `flutter-android`, `flutter-ios` | Web `dev` build rebuilt and used by the browser check; Android: no SDK on this machine; iOS: needs macOS | Web: IMPLEMENTED AND VERIFIED · Android, iOS: BLOCKED BY ENVIRONMENT | Section K tasks 3–4 | M01-B |
| B2 | Design tokens and themes as specified; no literals outside the design system | `lib/core/design_system/` | same | `components_test`, `contrast_test`, `source_rules_test` | 334 Flutter tests passed | IMPLEMENTED AND VERIFIED | — | M01-B |
| B3 | Three role shells, responsive, goldens light/dark, text scale 1 and 2 | Adaptive shell | `lib/features/shells/` | `shells_golden_test` etc. | Goldens passed (pixel comparison on Windows, ADR-015) | IMPLEMENTED AND VERIFIED (Windows); rendered only on Linux CI | Section L | M01-B |
| B4 | Router per account type; no role switcher | go_router redirect | `lib/core/routing/` | redirect unit tests | Passed; new parent-only route checked: staff cannot open it (widget test) | IMPLEMENTED AND VERIFIED | — | M01-B |
| B5 | Generated API client; diagnostics screen | swagger_parser output | `packages/cimhans_api/` | `generate_api_client.sh --check` | Exit 0, "up to date" | IMPLEMENTED AND VERIFIED | — | M01-B |
| B6 | Text placeholder in dev; release build refuses without the official logo | Branding check | `tool/check_branding.dart`, `assets/branding/README.md` | `check_branding_test` | `dart run tool/check_branding.dart`: exit 1 listing the 4 missing files, by design | IMPLEMENTED AND VERIFIED · logo files: REQUIRES CLINIC DECISION (D1) | Logo files | M01-B |
| B7 | All strings in ARB files | `lib/l10n/app_en.arb` | same | `source_rules_test`, `flutter gen-l10n` | 10 new strings added there; generated files committed | IMPLEMENTED AND VERIFIED locally | CI run | M01-B |
| B8 | CI: analyze, test, web build | `.github/workflows/ci.yml` | same | — | Same commands pass locally | IMPLEMENTED BUT UNVERIFIED (remote CI never ran) | First push | M01-B |

## E. M02 traceability (authentication and accounts)

| ID | Expected behaviour | Implementation | Source | Test | Evidence in M02.5 | Status | Remaining | Milestone |
|---|---|---|---|---|---|---|---|---|
| C1 | ID tokens verified; user loaded from PostgreSQL on each request; claims never used for roles | `TokenAuthenticator`, `FirebaseIdentityProvider`; no account cache (ADR-018) | `backend/src/core/auth/` | `firebase-identity-provider.spec.ts`, `test/emulator` | Emulator suite 9/9 on PGlite and on PostgreSQL 17 | IMPLEMENTED AND VERIFIED (emulator) | Real project: BLOCKED BY EXTERNAL CONFIGURATION (D3) | M02 |
| C2 | Inactive users and tokens older than `tokens_valid_after` get 401 | `auth_time` against `users.tokens_valid_after` | same | `me.spec.ts`, `access.spec.ts`, `test/emulator` | Browser `account` flow: a deactivated parent sees "This account is not active" and can sign out | IMPLEMENTED AND VERIFIED | F-13 note | M02 |
| C3 | Registration and invitation acceptance alone use `@IdentityTokenOnly()` | Policy decorators | `backend/src/modules/accounts/` | `routes.spec.ts` | Passed | IMPLEMENTED AND VERIFIED | — | M02 |
| C4 | Staff without a second factor reach only enrolment endpoints | Guard order: `mfa_required` before permissions | `backend/src/core/auth/access.guard.ts` | `routes.spec.ts`, `test/emulator` | New emulator test: invited therapist gets `403 mfa_required` on `/admin/roles` until the factor is enrolled, then `403 forbidden` (no permission) | IMPLEMENTED AND VERIFIED | — | M02 |
| C5 | Step-up (sign-in ≤ 5 min) on role changes, audit export, staff deactivation | Step-up check in the guard | same | `routes.spec.ts` | Role changes and invitations pinned | PARTIALLY IMPLEMENTED (audit export and staff deactivation do not exist yet) | Add when those endpoints are built | M02 → later |
| C6 | Pending consents block everything except `/me*`, `/auth/*` | Consent gate | `backend/src/core/auth/` | `routes.spec.ts`, `me.spec.ts`, `test/emulator` | Browser `consent` flow | IMPLEMENTED AND VERIFIED | — | M02 |
| C7 | Rate limits, 429 + `Retry-After`, stricter on `/auth/*` | In-memory throttler storage (ADR-019) | `backend/src/core/http/rate-limit.ts` | `rate-limit.spec.ts` | Passed | IMPLEMENTED AND VERIFIED for one instance | Shared store: DEFERRED TO A LATER MILESTONE (M10; §P.3) | M02 |
| C8 | Bootstrap CLI once, audited | CLI | `backend/src/cli/` | `bootstrap.spec.ts`, `test/emulator` | Passed on both databases | IMPLEMENTED AND VERIFIED | — | M02 |
| C9 | Audit rows for every write and every denied patient-scoped request | Audit service in the same transaction; denials in their own | `backend/src/core/audit/` | `audit.spec.ts` (+ new rollback test), endpoint tests | Passed on PostgreSQL 17; a failed write leaves neither the change nor its audit entry | IMPLEMENTED AND VERIFIED | — | M02 |
| C10 | Flutter sign-in, registration, verification, second factor, invitation, consent review, sign out (everywhere) | Session, router, auth screens | `apps/cimhans_care/lib/` | widget, accessibility, golden tests; web check | 334 tests; browser: 8 flows passed | Web: IMPLEMENTED AND VERIFIED · Android, iOS: BLOCKED BY ENVIRONMENT | Builds on Android and iOS | M02 |
| C11 | Emulator tests in CI; no real credentials | CI job `backend-auth-emulator` (now on PostgreSQL 17) | `.github/workflows/ci.yml` | — | Same suite passed locally on both databases | IMPLEMENTED BUT UNVERIFIED (remote CI never ran) | First push | M02 |

Requirement-level items of M02:

| Requirement | Status | Evidence / remaining |
|---|---|---|
| AUTH-04 staff second factor (SMS) | IMPLEMENTED AND VERIFIED (emulator, browser) | Outside the emulator the web needs reCAPTCHA: REQUIRES CLINIC DECISION (ADR-020) |
| AUTH-04 authenticator app (TOTP), "preferred" | NOT IMPLEMENTED | The emulator refuses TOTP (probed); needs Identity Platform: REQUIRES CLINIC DECISION (ADR-020, D3) |
| AUTH-04 parents may opt in | IMPLEMENTED AND VERIFIED (new in M02.5) | 5 widget tests, browser flow `security` |
| AUTH-07 sign out of all devices | IMPLEMENTED AND VERIFIED | Browser flow `parent` |
| AUTH-12 App Check | NOT IMPLEMENTED | BLOCKED BY EXTERNAL CONFIGURATION (Firebase project, D3) and ADR-020 |
| AUTH-13 privacy requests "in Settings" | PARTIALLY IMPLEMENTED | Endpoints built and tested (`privacy-requests.spec.ts`); no app screen (F-09) |
| Password reset | IMPLEMENTED AND VERIFIED | Browser flow `password` |

## F. Issues

Severity: Critical, High, Medium, Low, Informational. "Before production" marks issues that
have no effect on development but must be resolved before real use.

| ID | Sev. | Component | Description | Root cause | Correction | Regression test | Verification | Limitations |
|---|---|---|---|---|---|---|---|---|
| F-01 | Medium | Backend tooling | AGENTS.md coverage targets (≥ 80 % lines overall, ≥ 90 % access-policy and domain code) were checked by reading reports only; `test:cov` passed whatever the coverage | No thresholds in `vitest.config.mts` | Thresholds added (`6bc3b09`) | The thresholds themselves | A partial run failed all three (44.9 %, 62.4 %, 26.2 %) with exit 1; the full run passes (93.4 %, 97.0 %, 98.2 %) | Lines only, as AGENTS.md states |
| F-02 | Medium | Web start-up | `web/flutter_bootstrap.js` overrode the SDK's private `_shouldInitProactively` so that Auth would not load `apis.google.com` on phones; private members can change in any SDK release | Workaround on a private API | Firebase Auth now starts through the public `initializeAuth` without a pop-up/redirect resolver (`3217f2c`) | `web_firebase_sdk_test.dart` fails if FlutterFire stops starting Auth through `initializeAuth` or the override returns; web check asks the SDK whether a resolver is set | Browser: all flows contacted only app, API, emulator; negative control without the wrapper failed with a request to `apis.google.com` | Pop-up and redirect sign-in are impossible (not used) |
| F-03 | Medium | Database tests | No test exercised a real server's concurrency: the acting user (`app.actor_user_id`) on pooled connections, concurrent migration runners, the same invitation accepted twice at once | PGlite has one connection | `postgres-server.spec.ts` (5 tests, PostgreSQL only) and an invitation race test (`23b7e15`) | Those tests | Mutation checks: without `FOR UPDATE` the race test failed (409 instead of 404); with a session-wide setting the acting-user tests failed | PostgreSQL-only tests skip on PGlite: they run in CI and with `TEST_DATABASE_URL` |
| F-04 | Low | Local set-up | `compose.yaml` fixed port 5432, which another PostgreSQL on this machine used | Hard-coded port | `POSTGRES_PORT` (`08764aa`) | — | Server started on 55432 | — |
| F-05 | Low | Dependencies | Dependabot did not watch the emulator folder's pinned Firebase CLI | Folder added after the config | Entry added (`5c06c23`) | — | — | Takes effect with a remote |
| F-06 | Medium, before production | PostgreSQL logging | On constraint violations PostgreSQL logs `DETAIL: Failing row contains (…)` with the row's values; in production that could put personal or clinical data into Cloud SQL logs | Default `log_error_verbosity` | Not applied: no production configuration exists yet | — | 42 such lines in the local server log during the tests (synthetic data) | Set `log_error_verbosity = terse` (database flag) with the deployment (M10) and review log access and retention |
| F-07 | Medium | App (AUTH-04) | Parents could not opt in to a second factor | Not built in M02 | Settings section and set-up page (`fa5a4c1`) | 5 widget tests, unit test, accessibility, goldens | Browser flow `security` passed against the emulator | Text message only; see F-11 |
| F-08 | Low | App accessibility (new code) | In the new Settings section the heading and its text formed one accessibility node, read as one heading | A list item is one semantics boundary | Heading made a node of its own; set-up page uses a scroll view | Widget test asserts heading semantics (fails without the fix) | Browser flow found it; passes now | Found before commit |
| F-09 | Medium | App (AUTH-13) | No screen to submit privacy requests, though AUTH-13 says "in Settings" (M02 submit) | M02's criteria listed only the endpoints | Not corrected in M02.5 (budget given to verification) | — | API tested | Task K-6 |
| F-10 | High, before production | Second factor outside the emulator | Text-message codes on the web need Google reCAPTCHA (third-party script, ADR-016); without a decision, staff could not set up their factor on the web with a real project | Firebase requirement (ADR-020 F1, F2) | Decision document ADR-020 (Proposed) | — | — | Needs CIMHANS approvals |
| F-11 | Informational | TOTP | The preferred factor is not built; the emulator cannot test it | Emulator limitation (probed) | ADR-020 | — | Probe: `400 Missing phoneEnrollmentInfo` | Needs a test project |
| F-12 | Low | Rate limits | Counted per API instance | ADR-019 | Conditions for a shared store documented (§P.3) | — | — | Before more than one instance |
| F-13 | Low | Operations | An account disabled only in the Firebase console keeps working until its ID token expires (≤ 1 h); deactivation in CIMHANS Care is immediate | No per-request call to Firebase (ADR-018) | Documented; database is authoritative | `me.spec.ts`, `access.spec.ts` for CIMHANS deactivation | Browser flow `account` | Runbook: always deactivate in CIMHANS Care |
| F-14 | Low | CI | Emulator job ran on PGlite only; no browser check in CI | — | Emulator job on PostgreSQL 17 (`d04532b`) | — | Not executed (no remote) | Browser job proposed (§P.6) |
| F-15 | Informational | Dependencies | 3 moderate advisories (backend dev tooling) and 7 (emulator folder), all development-only | Transitive `glob`/`minimatch` | None compatible (section I) | — | `npm audit --omit=dev`: 0 | Re-check monthly |

Reviewed without finding a defect: guard order, transaction and audit handling, parameterised
SQL, problem+json rendering, request logs (ids only), Firebase error mapping, debug messages,
emulator-address persistence, no client-side-only security (section P.1).

## G. Test results (final code)

All commands run on 2026-12-22 on the final code of this branch (before the documentation-only
commit), in Git Bash. Backend tests with `VITEST_MAX_WORKERS=1`.

| Suite | Directory | Command | Exit | Result | Coverage / notes |
|---|---|---|---|---|---|
| Format | `backend/` | `npm run format:check` | 0 | All files formatted | — |
| Lint | `backend/` | `npm run lint` | 0 | 0 warnings | — |
| Types | `backend/` | `npm run typecheck` | 0 | — | — |
| Tests + coverage, PGlite | `backend/` | `npm run test:cov` | 0 | 29 files (27 passed, 2 skipped); 247 tests: **233 passed, 14 skipped** | Statements 93.2 % (864/927), branches 85.8 % (423/493), functions 93.86 %, lines 93.37 % (831/890); `src/core/auth` 97.0 % (129/133), `src/modules` 98.2 % (375/382); thresholds met |
| Tests, PostgreSQL 17.12 | `backend/` | `TEST_DATABASE_URL=… npm test` | 0 | 28 files passed, 1 skipped; **238 passed, 9 skipped** (emulator tests) | 0 leftover test databases afterwards |
| Emulator suite, PGlite | `backend/` | `FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099 npm run test:emulator` | 0 | **9 passed** | Emulator from `infrastructure/local/firebase-emulator` |
| Emulator suite, PostgreSQL 17.12 | `backend/` | same, with `TEST_DATABASE_URL` | 0 | **9 passed** | — |
| Contract | `backend/` | `npm run openapi:check` | 0 | Up to date | `contracts/access-policies.md` checked by `routes.spec.ts` |
| Format | `apps/cimhans_care/` | `dart format --output=none --set-exit-if-changed .` | 0 | — | — |
| Analyzer | `apps/cimhans_care/` | `flutter analyze` | 0 | No issues | — |
| Tests | `apps/cimhans_care/` | `flutter test --concurrency=1` | 0 | **334 passed** | Accessibility 66; auth goldens 23; component goldens 8 |
| API client | `apps/cimhans_care/` | `tool/generate_api_client.sh --check` | 0 | Up to date | — |
| Branding | `apps/cimhans_care/` | `dart run tool/check_branding.dart` | 1 | 4 logo files missing | Expected until D1 |
| Web build | `apps/cimhans_care/` | `flutter build web --dart-define-from-file=config/dev.json --no-web-resources-cdn` | 0 | Built | — |
| Browser | root | `WEB_CHECK_DATABASE_URL=… node infrastructure/local/web-check/web-check.mjs` | 0 | **8 flows passed**: parent (78 requests), staff (85), security (63), invitation (135), consent (63), password (35), offline (60), account (32) | Only the app, the API and the emulator contacted; API on PostgreSQL 17 |

**Changes against the M02 baseline**

| Suite | M02 | M02.5 | Why |
|---|---|---|---|
| Backend, PGlite | 231 passed, 8 skipped (239) | 233 passed, 14 skipped (247) | +1 audit rollback test, +1 concurrent invitation acceptance (both run on PGlite); +5 PostgreSQL-only tests and +1 emulator test (both skipped on PGlite) |
| Backend, PostgreSQL 17 | not run locally | 238 passed, 9 skipped | 231 + 2 + 5; the 9 skipped are the emulator tests |
| Emulator suite | 8 | 9 | Invitation acceptance with real ID tokens |
| Coverage | 93.37 % lines, 97.0 % / 98.2 % | unchanged | No backend source changed; tests only |
| Flutter | 325 | 334 | +5 Settings widget tests, +1 unit test, +2 accessibility tests and +1 golden for the new screen |
| Accessibility | 64 | 66 | New screen, light and dark |
| Auth goldens | 22 | 23 | New screen; the two Settings goldens were regenerated for the new section and viewed; the staff second-factor goldens are unchanged after the form was shared |
| Browser flows | 3 | 8 | `security`, `consent`, `password`, `offline`, `account`; `invitation` now accepts a real invitation |

Limitations: PostgreSQL 17 ran in Docker on this machine, not in CI; the emulator is not
Firebase; headless Chrome with a phone user agent is not a phone.

## H. Platform matrix

| Platform | Configured | Builds | Runs | Sign-in verified | Remaining |
|---|---|---|---|---|---|
| Web | Yes (`dev`, `staging`, `prod` configs) | Yes (`dev`, this checkpoint) | Yes, headless Chrome | Yes, against the emulator (8 flows) | Real Firebase project; ADR-020 decisions |
| Android | Yes (flavors) | **Not built**: no Android SDK | No | No | Task K-3 |
| iOS | Yes (schemes) | **Not built**: needs macOS and Xcode | No | No | Task K-4 |
| PostgreSQL 17 | Yes (`compose.yaml`, CI service) | — | Yes, 17.12 local | Backend suites passed | CI run |
| Firebase Auth emulator | Yes (pinned CLI) | — | Yes | Yes (backend suite, browser) | — |
| Remote CI | Yes (`ci.yml`, 6 jobs) | Never run | No | No | Remote repository (K-1) |

## I. Dependency report

| Area | Command | Finding | Production / dev | Direct / transitive | Fix available | Action |
|---|---|---|---|---|---|---|
| Backend runtime | `npm audit --omit=dev` | 0 vulnerabilities | production | — | — | none |
| Backend tooling | `npm audit` | 3 moderate: `@nestjs/cli` 11.0.24 → `glob` 13.0.6 → `minimatch` 10.2.6 (GHSA-3g3m-2fjr-6pw4, GHSA-qxr8-q827-836c, GHSA-g3hv-75wg-m249, GHSA-c859-jr93-m5j4) | dev | transitive of a direct dev tool | Only `@nestjs/cli` 12 (major; ESM; ADR-009 plans it for M09) | Not applied; no untrusted input reaches these globs |
| Emulator folder | `npm audit` | 7 moderate via `firebase-tools` 16.0.1 (latest) → `archiver`, `exegesis` → `glob` 10.5.0, `minimatch` 9.0.9 | dev (local and CI only) | transitive | `npm audit fix` changes nothing; the offered "fix" is a downgrade to 13.11.2 | Not applied; Dependabot now watches it |
| Backend outdated | `npm outdated` | Minor/patch: PGlite 0.6.4, @swc/core 1.16.32, express 5.3.0, globals, typescript-eslint; majors: NestJS 12, TypeScript 7, @types/node 26 | mixed | direct | — | None applied: no advisory, exact pins, ADR-009 for majors |
| Flutter | `flutter pub outdated` | Direct and dev dependencies current; transitive `material_color_utilities`, `test_api` pinned by the SDK; `vector_math` 2.4.3 → 2.4.4 | — | transitive | — | None applied (no advisory) |
| API client | `flutter pub outdated` | none | — | — | — | — |

No dependency was added, upgraded or removed in M02.5.

## J. Decision register

Defaults are the documented assumptions in `docs/00-plan-review.md`; "approval" names who
decides. Nothing here is decided by this report.

| # | Decision | Current assumption | Alternatives | Recommendation | Reasoning and consequences | Approval | Needed by |
|---|---|---|---|---|---|---|---|
| D1 | Official logo files | Text placeholder; release builds refuse | — | Supply `cimhans-logo.svg`, `cimhans-logo-1024.png` (1024 px wide, transparent), `cimhans-symbol.svg`, `cimhans-symbol-1024.png` (1024 × 1024) to `assets/branding/` | Only the official logo may be used; no release build until then | CIMHANS | Before any release build |
| D2 | Hosting and region | Google Cloud `asia-south1` | Other region or provider | Decide together with D3, knowing that Firebase Authentication runs from US data centres (ADR-020 F10) | Data location is a privacy question for advisers, not engineering | CIMHANS + privacy adviser | Staging by M05, M10 |
| D3 | Authentication provider | Firebase → Identity Platform | Other managed provider | Keep; create a test project first to prove TOTP and SMS (ADR-020) | Blaze plan and Identity Platform are financial commitments | CIMHANS | Before M09 |
| D4 | Booking policy | 24 h hold, ≥ 2 h lead, ≤ 60 days, cancel ≥ 24 h | Clinic's own values | Confirm or change | Needed for M04/M05 booking | CIMHANS | M04 |
| D5 | Service catalogue, durations, fees | Not bookable until configured | — | CIMHANS configures; never invented | — | CIMHANS | M04 |
| D6 | Online consultation platform | Staff-entered links | Integrated platform | Confirm | — | CIMHANS | M05 |
| D7 | Notification channels | Push, in-app, email | SMS (DLT registration), WhatsApp | Confirm; SMS for the second factor is separate (ADR-020) | — | CIMHANS | M07 |
| D8 | Guardian verification | In-person document check | — | Confirm procedure | — | CIMHANS | M04 |
| D9 | Consent and legal texts | NOT LEGAL TEXT placeholders | — | Legal drafting and translation | Placeholders block production | CIMHANS + legal | M02 drafts, M10 final |
| D10 | Retention, deletion procedure | Configurable; deactivate and erase non-required data | — | Decide; also the privacy-request response time | AUTH-13 processing in M07 | CIMHANS + legal | M07 |
| D11 | Staff roles | As in `05-permissions.md` | — | Confirm | Seeded roles exist | CIMHANS | M02 (open) |
| D12 | Messaging policy | Parents ↔ assigned therapists, clinic hours, not for emergencies | — | Confirm; urgent-help numbers needed for M03 D1/D5 | M03 shows the notice | CIMHANS | M03 (texts), M07 |
| D13 | Clinical-note visibility | Author only | Care team | Confirm | — | CIMHANS clinical lead | M06 |
| D14 | Payments and GST | Records only, payments disabled | A provider CIMHANS approves | Keep disabled until approved | — | CIMHANS + CA | M08 |
| D15 | Address and hours | Public listing (500085), Mon–Sat hours | Filings (500072) | Confirm | Shown by `GET /clinic` (M03 D1) | CIMHANS | **M03** |

| ADR | Status | Note from M02.5 |
|---|---|---|
| ADR-004 Firebase / Identity Platform | Proposed (D3) | ADR-020 adds what TOTP and App Check need |
| ADR-005 `asia-south1` | Proposed (D2) | Auth data location (F10) belongs to the same decision |
| ADR-010 PGlite locally, PostgreSQL 17 decides | Accepted | Now also verified locally on 17.12; catalog parity checked |
| ADR-015 goldens compared on Windows only | Accepted | Risk and option in §P.6 |
| ADR-016 no third-party web requests | Accepted, amended | Public `initializeAuth` instead of the private override; reCAPTCHA question moved to ADR-020 |
| ADR-018 no account cache | Accepted | Local observation: `GET /me` median 10 ms (§P.4); keep, re-measure in M09 |
| ADR-019 in-memory rate limits | Accepted for now | Conditions for a shared store added |
| ADR-020 second factor and App Check | **Proposed** | `docs/decisions/ADR-020-web-second-factor-and-app-check.md`: six approvals listed |

## K. Tasks for the user, by priority

| # | Task | Why | Blocks | Precise action |
|---|---|---|---|---|
| K-1 | Create a private remote repository and keep backups | The only copy is on this machine; CI has never run | A11, B8, C11 evidence; safety of the work | Section B plan; meanwhile `git bundle create … --all` to an encrypted drive. Tell the agent explicitly if it should add the remote and push. |
| K-2 | Review this report and the branch, then decide whether to merge `m02-5-engineering-verification` (and the earlier milestone branches) into `main` | Nothing is merged; the rules forbid merging unverified changes | Clean start of M03 | Read sections A, F, M; merge with `git merge --no-ff` or via pull request once CI exists |
| K-3 | Install the Android toolchain (Windows) | Android was never built | Android verification (not M03) | Android Studio → SDK Manager: SDK Platform (the API level `flutter doctor` asks for), Build-Tools, Command-line Tools, Platform-Tools. Use Java 17 (the project targets 17; this machine's Java 22 may not suit Gradle): `flutter config --jdk-dir "C:\Program Files\Android\Android Studio\jbr"`. Then `flutter doctor --android-licenses`, `flutter doctor -v`, and in `apps/cimhans_care`: `flutter build apk --debug --flavor dev --dart-define-from-file=config/dev.json`. On a device or emulator use a `dev.local.json` with `http://10.0.2.2:3000` (`config/README.md`). The SDK and an emulator image need about 10 GB; with about 5 GB of free memory prefer a USB phone over the emulator. |
| K-4 | iOS build environment | iOS was never built | iOS verification (not M03) | A Mac with current Xcode and CocoaPods; `flutter build ios --flavor dev --dart-define-from-file=config/dev.json --no-codesign`; signing and devices need an Apple Developer account (cost) |
| K-5 | Clinic content for M03 | M03 shows clinic details and the urgent-help notice | M03 D1, D5 (otherwise marked placeholders) | Confirm address and hours (D15), urgent-help numbers and the messaging notice wording (D12), and the staff idle-lock time (M03 D6) |
| K-6 | Schedule the privacy-request screen (AUTH-13) | API exists, no screen | M02 completeness, not M03 | Approve building it early in M03 (form: kind, details; list of own requests with status; no promised response time until D10) |
| K-7 | ADR-020 approvals and a Firebase test project (D3) | Second factor outside the emulator, TOTP, App Check | Production (M09/M10), not M03 | Answer the six questions in ADR-020; a test project needs a Google account owned by the clinic |
| K-8 | Logo files (D1) | Release builds refuse without them | Any release | Files as in decision D1 |
| K-9 | Production log settings (F-06) | Row contents in PostgreSQL error logs | Production | Record `log_error_verbosity = terse` in the M10 deployment checklist |

## L. Technical debt

| Class | Items |
|---|---|
| Security and privacy | Second factor outside the emulator and App Check undecided (ADR-020); PostgreSQL error-log verbosity (F-06); Firebase-console-only deactivation (F-13, runbook); authentication data in US data centres (adviser review); rate limits per instance (ADR-019) |
| Verification | Remote CI never ran; browser check not in CI; goldens pixel-compared on Windows only (ADR-015); emulator cannot test TOTP, reCAPTCHA or production abuse protection; no real device tested |
| Platforms and builds | No Android or iOS build ever; release builds blocked by the logo (D1, intended) |
| Code and architecture | AUTH-13 screen missing; `@nestjs/cli` 11 dev advisories until the NestJS 12 upgrade (ADR-009, M09); no shared date helper yet for Asia/Kolkata display (first needed in M03) |
| Documentation and process | `response.md` untracked by choice; decision register depends on CIMHANS answers (D1–D15, ADR-020) |

## M. Recommendation

**CONDITIONAL GO FOR M03.**

Justification: every M01-A, M01-B and M02 acceptance criterion that can be verified on this
machine was verified again on the final code, now also on PostgreSQL 17 and with more browser
flows; no Critical issue exists and the one High issue (F-10) concerns production use outside
the emulator, which M03 does not need. M03 (dashboards, `GET /clinic`, support screen, staff idle
lock) builds on the verified session, access pipeline and design system.

Conditions:

1. M03 starts on a new branch from this one (`m03-dashboards`), after the user has reviewed this
   checkpoint (K-2); nothing is merged into `main` without that review.
2. The remote repository is set up early in M03 (K-1), so that CI runs for the first time and
   gives A11, B8 and C11 their remote evidence.
3. Clinic texts for `GET /clinic` and the support screen (K-5) are supplied or shown as clearly
   marked placeholders; no address, hours or numbers are invented.
4. The privacy-request screen (K-6) is scheduled.
5. Every report keeps stating: Android and iOS not built; second factor, TOTP and App Check not
   verified outside the emulator; not production-ready.

## N. Reproducing these results from a clean checkout

Windows with Git Bash (PowerShell equivalents in `AGENTS.md`); Node 24, Flutter 3.50.3, Docker.

```bash
# Backend on PGlite
cd backend && npm ci && cp .env.example .env
npm run format:check && npm run lint && npm run typecheck
VITEST_MAX_WORKERS=1 npm run test:cov          # thresholds enforced
npm run openapi:check

# PostgreSQL 17 (local Docker); choose your own password in infrastructure/local/.env
cp infrastructure/local/.env.example infrastructure/local/.env   # set POSTGRES_PASSWORD, POSTGRES_PORT if 5432 is taken
docker compose -f infrastructure/local/compose.yaml up -d
export TEST_DATABASE_URL=postgres://cimhans:<password>@127.0.0.1:<port>/postgres
cd backend && VITEST_MAX_WORKERS=1 npm test     # includes postgres-server.spec.ts

# Firebase Auth emulator suite (starts and stops its own emulator)
cd infrastructure/local/firebase-emulator && npm ci --ignore-scripts && npm run test:backend

# Flutter
cd apps/cimhans_care && flutter pub get
dart format --output=none --set-exit-if-changed . && flutter analyze
flutter test --concurrency=1
flutter build web --dart-define-from-file=config/dev.json --no-web-resources-cdn

# Browser check: emulator (npm start in firebase-emulator), API (npm run start:dev, or on
# PostgreSQL with DATABASE_URL), and build/web served on http://localhost:8080
WEB_CHECK_DATABASE_URL=postgres://cimhans:<password>@127.0.0.1:<port>/cimhans_care \
  node infrastructure/local/web-check/web-check.mjs

# Clean up the local PostgreSQL (deletes its volume: synthetic data only)
docker compose -f infrastructure/local/compose.yaml down -v
```

Cleanup done at the end of this checkpoint: background emulator, API and static server stopped;
the PostgreSQL 17 container and its volume removed (`down -v`); the local
`infrastructure/local/.env` deleted; Docker Desktop, which this session had started, quit.

## O. M03 preparation

Sequence (M03 criteria D1–D6 in `08-milestones.md`):

1. Branch `m03-dashboards`; write `docs/milestone-briefs/` for M03 first.
2. `GET /clinic` (D1, public): from clinic settings, placeholders until K-5.
3. Dashboard endpoints per account type (D2), with relationship tests (two families, two
   therapists) and the 401/403/404 authorisation set from AGENTS.md §6.
4. Response-shape tests that no percentage, score or comparison appears (D3).
5. Admin overview chart with a table alternative and no patient names (D4).
6. Support screen and emergency notice per `06-ui-spec.md` §6.5 (D5).
7. Staff idle lock on the web (D6), value from CIMHANS.
8. AUTH-13 screen if approved (K-6).

Prerequisites: K-1 early; K-5 texts or placeholders; a shared Asia/Kolkata date and time helper
in `lib/core/` (the first dashboards show dates).

Reusable parts: `AccessGuard` policies and `@RequirePermissions`, the patient-access service
(404 on a missing relationship, audited denial), the audit service, `runUnitOfWork`,
problem+json errors; in the app `sessionProvider` (permissions), `callApi`/`ApiProblem`,
`EmptyState`, `ErrorState`, `LoadingSkeleton`, `OfflineBanner`, the adaptive shells (replacing
`PlaceholderPage`), the golden and accessibility helpers, and the web check for new flows.

M03 readiness: ready to start under the conditions in section M. Not started in M02.5.

---

## P. Detailed reviews (§7–§22)

### P.1 The nine areas to look at hardest (from `response.md` §12)

| # | Area | Finding and evidence | Action in M02.5 | Remaining risk |
|---|---|---|---|---|
| 1 | Private SDK shim in `flutter_bootstrap.js` | Relied on `_shouldInitProactively` | Replaced by the public `initializeAuth` without a resolver (F-02); test pins FlutterFire's call; browser negative control | Pop-up/redirect sign-in impossible (unused) |
| 2 | Emulator address in browser storage | Kept only when the build names an emulator (`dev`); it is an address, neither a token nor health data; a build without the emulator turns the setting off (`auth_gateway_test.dart`) | None needed | A `dev` build is never deployed (configs) |
| 3 | Fake identity provider vs emulator ("step 9") | The fake covers the whole authorisation matrix quickly; the emulator suite proves the real token path (signature-free emulator tokens, claims, revocation, second factor, now invitation acceptance) | +1 emulator test; suite also on PostgreSQL 17 and in CI on 17 | Emulator tokens are unsigned: signature checks only with a real project |
| 4 | ADR-018 / ADR-019 | One indexed lookup per request; local `GET /me` median 10 ms, p90 23 ms (n = 37); limits per instance | Conditions for a shared store (§P.3) | Re-measure in M09 under load |
| 5 | Error mapping `reasonFor` | Unknown codes → "unavailable"; wrong password and unknown address alike; 25 codes tested; factor removal on an old sign-in → "sign in again" | Test extended | Whether disabled accounts are revealed depends on the project's email-enumeration protection (check with D3) |
| 6 | Client-side checks | Router and session only guide. The backend enforces staff second factor per request (`403 mfa_required`, emulator test); a staff member who removed their factor through the SDK would be refused from the next sign-in on (at the latest when the current ID token expires, ≤ 1 h) | None needed | — |
| 7 | Browser check limits | Headless Chrome with a phone user agent; English labels; not in CI | 8 flows; database preconditions only through `WEB_CHECK_DATABASE_URL` | Not a real phone; CI job proposed (§P.6) |
| 8 | Goldens on Windows only (ADR-015) | Pixel comparison only where they were made; Linux CI renders them | None | A visual change made on Linux/macOS is caught only on Windows (§P.6) |
| 9 | Debug messages | Only the Firebase error code or type, never messages | None needed | — |

### P.2 Database on PostgreSQL 17 (§6)

- Server: PostgreSQL 17.12 (`postgres:17-alpine`, `infrastructure/local/compose.yaml`), port
  55432 on 127.0.0.1, own volume, random password in an ignored file; never connected to any
  other database on the machine.
- Empty database: 10 migrations, 1 reference seed, 2 dev seeds; re-run applies nothing. 57
  tables, 252 functions in schema `public`, 108 triggers, 147 foreign keys;
  no invalid constraints or indexes.
- Catalog comparison PGlite (PostgreSQL 19.0) vs 17.12 after migration: identical columns (628),
  constraints apart from NOT NULL (541), indexes (142), own functions (64, same source hashes),
  triggers (108) and seeded rows in all 57 tables. Differences: 413 NOT NULL constraints that
  PostgreSQL 18+ lists as constraints, and `btree_gist` 1.9 vs 1.7 (24 extra support functions).
- Pooled connections: the acting user is transaction-local; a connection reused after a unit of
  work, also after a failed one (`22012`), has no acting user; two concurrent transactions keep
  their own. Shutdown closes every pooled connection.
- Write and audit consistency: a change and its audit entry roll back together.
- Each test database is created and dropped by the tests; none left afterwards.
- Never presented as equivalent: PGlite results are reported separately from PostgreSQL 17.

### P.3 Rate limits and a shared store (§11)

Today: fixed 60 s windows in memory per API instance (ADR-019), keys per address and per user,
stricter on `/auth/*`. Exact as long as one instance serves requests.

A shared store is justified when any of these holds: Cloud Run may run more than one instance;
limits must survive deployments and restarts; abuse is observed that per-instance counting lets
through. Options without new services first: a PostgreSQL table with one upsert per request and
expiry by the existing job queue (pg-boss). A managed Redis is the alternative if the database
load matters; it is a new service with cost and needs approval. Nothing was added.

### P.4 Performance (§19)

Local observation only (one user, API on PostgreSQL 17 in Docker, emulator tokens without
signatures): `GET /me` 200 median 10 ms, p90 23 ms (n = 37); `GET /consent-documents/current`
median 3 ms; `POST /auth/register-parent` median 43 ms. The per-request account lookup (ADR-018)
is not a measurable cost at this scale; no cache was added. Pool: 10 connections
(`DATABASE_POOL_MAX`), closed on shutdown (tested). Re-measure with realistic load in M09.

### P.5 Authentication, MFA and Firebase (§8–§10)

- Backend: `verifyIdToken` without per-request revocation calls; revocation by `auth_time`
  against `tokens_valid_after`; guard order policy → public → 401 → inactive → unregistered →
  second factor (staff) → consent → permissions → step-up.
- Sign-out: this device (Firebase sign-out) and all devices (API sets `tokens_valid_after`,
  audited, then signs out). Browser-verified.
- Environment separation: the emulator is used only by `dev` builds and only through
  `FIREBASE_AUTH_EMULATOR_HOST` on the backend; staging/prod configs have no Firebase values yet
  (D3), so those builds cannot sign in (unavailable gateway, tested).
- `contracts/access-policies.md` matches the routes (`routes.spec.ts` fails when stale; passed).
- Staff SMS: required, verified with the emulator. Recovery when a staff member loses the phone:
  no procedure yet (ADR-020 approval 3 proposes an audited super-admin reset).
- TOTP: not built; not claimed as tested (ADR-020 F5–F7).
- Parents: optional SMS factor built in M02.5 (`lib/features/settings/second_factor_settings.dart`);
  enrolment and removal happen at the identity provider, so they are not in the CIMHANS audit
  log.
- reCAPTCHA and App Check: decision document ADR-020; ADR-016 not weakened; no verification
  system circumvented (the testing switch is used only with the emulator).

### P.6 CI strategy (§17)

Jobs: `backend` (PGlite, coverage thresholds), `backend-postgres` (PostgreSQL 17),
`backend-auth-emulator` (now on PostgreSQL 17), `flutter` (analyze, test, web build; goldens
rendered, pixel-compared only on Windows), `flutter-android`, `flutter-ios`. None has run.
Proposals, not added: a `web-check` job (build web, start emulator and API, run the 8 flows;
about 10 minutes); a Windows job for pixel-comparing goldens, or regenerating them on Linux in CI
(either is an ADR-015 change). No comparison or threshold was relaxed.

### P.7 Audit and logging (§12)

Written and asserted by tests: `user.register`, `user.bootstrap`, `user.update`,
`invitation.create`, `invitation.accept`, `invitation.revoke`, `role.grant`, `role.revoke`,
`consent.grant`, `user.sign_out_everywhere`, `privacy_request.submit`, and denied patient-scoped
requests (`outcome = denied`). Not yet existing, so not audited: staff deactivation, audit export,
clinical reads (later milestones). Second-factor changes happen at Firebase (not in our log).
Logs checked: the API log of the whole browser session (707 lines) and all test output contain
no tokens, email addresses, passwords, names or phone numbers; request log entries hold request
id, method, path, status, duration and user id. PostgreSQL's own log does (F-06).

### P.8 Flutter architecture and branding (§13)

Riverpod and go_router as specified; screens use only the design system; strings in ARB; the
new second-factor form is shared by staff and parents. Brand colours #000000, #171717, #F5F5F5,
#FFFFFF unchanged; the official logo is not in the repository and no substitute was drawn; the
release branding check still refuses (B6). Required files: decision D1 and
`assets/branding/README.md` (SVG and 1024 px PNG of the full logo, white on transparent; SVG and
1024 × 1024 PNG of the symbol; copies of the PNGs in `apps/cimhans_care/assets/branding/`).
Recommendations for M03, not implemented: an Asia/Kolkata date helper; list and dashboard pages
as `SingleChildScrollView` or as several list items, so headings stay separate accessibility
nodes (F-08).

### P.9 Privacy (§20)

Consent documents remain NOT LEGAL TEXT placeholders; no legal text was written. Firebase
Authentication processes sign-in data in the United States (ADR-020 F10); no conclusion is drawn
here. The application is not described as compliant or production-ready. Only synthetic data was
used.
