# Milestone brief · M02 Authentication and accounts

Work in the repository root. `AGENTS.md` rules apply and take precedence.

## Goal

Real sign-in and account management with Firebase Authentication (decision D3, proposed), roles
and permissions loaded from PostgreSQL on every request, and the app routing each account to its
own shell. Requirements AUTH-01…14 and ADM-13.

## Read first

- `AGENTS.md`; `docs/08-milestones.md` § M02 (C1–C11)
- `docs/02-architecture.md` §4.2, §6, §7; `docs/04-api-spec.md` §1–3, M02 table and §6
- `docs/05-permissions.md`; `docs/03-database-schema.md` (users, roles, invitations, consents, audit)
- Code: `backend/src/core/auth/*`, `backend/src/app.module.ts`, `backend/test/e2e/http.spec.ts`

## Before you start

- `git switch main && git switch -c m02-authentication`; M01-B merged and green.
- Use the **Firebase Local Emulator Suite** for development and tests. Do not create or use real
  Firebase projects, and never commit service-account keys; deployed environments will use
  Application Default Credentials (M10).

## Backend steps (one commit each)

1. **Data access:** introduce Kysely (ADR-003) behind the existing `Database` interface with
   dialects for `pg` and PGlite, and generated table types. If a reliable PGlite dialect is not
   available, keep the parameterised executor and record the alternative as an ADR.
2. **Transactions and audit:** a helper that runs a unit of work in one transaction after setting
   `app.actor_user_id`; an `AuditService` writing `audit_logs` (actor, action `domain.verb`,
   outcome, entity, patient id, request id, IP) for all writes and denied patient-scoped requests.
3. **Authenticator:** replace `NoIdentityProviderAuthenticator` with one that verifies Firebase ID
   tokens (signature, audience, issuer, expiry), loads the user, status, account type and
   permissions (cache ≤ 60 s, invalidated on role or status change), and rejects inactive users
   and tokens issued before `tokens_valid_after`.
4. **New policy `@IdentityTokenOnly()`:** valid token, no `users` row yet. Only
   `POST /auth/register-parent` and `POST /auth/accept-invitation` may use it; extend the e2e test
   that enumerates routes to enforce this.
5. **Endpoints:** those of the M02 table in `docs/04-api-spec.md`, with DTO validation and
   problem+json errors. Invitations: random token, only its hash stored, single use, expiry from the
   `invitations.expiry_hours` setting.
6. **Staff MFA:** staff (therapist and admin accounts) without a second factor reach only
   enrolment and `/me`. **Step-up:** SU routes require `auth_time` within 5 minutes, else `401` with
   code `reauthentication_required`. **Consent gate** as in `04-api-spec.md` §6.
7. **Rate limiting** (`@nestjs/throttler`): per user and per IP; stricter on `/auth/*`; `429` with
   `Retry-After`.
8. **Bootstrap CLI** (`npm run bootstrap`): creates the first super admin and the first clinical
   director from command-line arguments, once; refuses when any admin exists; audited.
9. **Tests:** e2e tests against the Auth emulator for every endpoint: success, 401, 403, wrong
   account type, inactive account, revoked tokens, MFA missing, step-up stale, consent pending.

## Flutter steps

10. `firebase_auth` wired to the emulator in `dev`; screens: welcome, sign in, parent registration
    (with placeholder consent texts marked "NOT LEGAL TEXT" outside production), email
    verification, password reset, staff invitation acceptance, MFA enrolment, consent review.
11. After sign-in, call `GET /me`; the router opens the shell for `accountType`. Sign out and
    "sign out of all devices" in Settings. Tokens stay inside the Firebase SDK.

## Must not

- Read roles or permissions from token claims. Offer any way to change role or account type.
- Put real phone numbers or emails in tests (use the emulator and `@example.com`).
- Mark consent texts as final; they stay placeholders until D9.

## Verify

```bash
cd backend && npm run format:check && npm run lint && npm run typecheck && npm test && npm run openapi:check
cd ../apps/cimhans_care && flutter analyze && flutter test
```

Run the e2e suite with the Auth emulator started (document the exact command you used).

## Report

`AGENTS.md` §7 format, plus: how tokens are verified, how revocation works, which routes use
which policy (generated list), and any deviation from `04-api-spec.md`.
