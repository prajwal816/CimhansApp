# 04 · API specification

| | |
|---|---|
| Implemented | `GET /api/v1/health/live`, `GET /api/v1/health/ready` (M01-A) |
| Contract | `contracts/openapi.json`, generated from the code (`npm run openapi:export`); CI fails when it is out of date. For implemented endpoints the contract is authoritative. |
| Everything else | **Planned.** Each milestone finalises its endpoints from §5 and updates this document. |

## 1. General rules

| Topic | Rule |
|---|---|
| Base URL | `https://<api-host>/api/v1` |
| Transport | HTTPS only (TLS 1.2+). HSTS and the other `helmet` security headers on every response. |
| Authentication | `Authorization: Bearer <Firebase ID token>` (M02). Until M02 every non-public route answers `401`, with `WWW-Authenticate: Bearer`. |
| Access policy | Every route declares exactly one: `@Public()`, `@AuthenticatedOnly()` or `@RequirePermissions(...)`. A route without one is refused (`403`) and a test fails. Relationship checks (which patient) happen in the service. |
| Formats | JSON in and out (`application/json`, ≤ 1 MB per request; uploads go to storage directly, §4). Field names camelCase. |
| Time | ISO 8601 with offset. Instants are returned in UTC (`2026-12-21T04:30:00Z`); the app shows them in Asia/Kolkata. Calendar dates are `YYYY-MM-DD` in clinic time. |
| IDs | UUIDs. Patients also have `patientNumber` (`CIM-YYYY-NNNNNN`) for display and front-desk search. |
| Money | Integer paise: `feePaise: 150000` means ₹1,500.00. A fee the clinic has not configured is `null` ("fee confirmed by the clinic"). |
| Caching | `Cache-Control: no-store` on every response. |
| Request id | `X-Request-Id` returned on every response (the caller's value if it matches `^[A-Za-z0-9._-]{8,100}$`, else a new UUID) and included in error bodies as `requestId`. |
| CORS | Only origins listed in `CORS_ORIGINS`; none by default; https only in staging and production. |
| Versioning | Breaking changes go to `/api/v2`. Additive changes (new fields, endpoints) stay in v1; clients ignore unknown fields. |

## 2. Errors (RFC 9457)

Every error is `application/problem+json`:

```json
{
  "type": "urn:cimhans-care:problem:validation_failed",
  "title": "Some of the information is not valid.",
  "status": 422,
  "instance": "/api/v1/parent/children",
  "code": "validation_failed",
  "requestId": "3f2c1a9e-4b7d-4c1e-9a2b-1c2d3e4f5a6b",
  "errors": [{ "field": "dateOfBirth", "message": "dateOfBirth must be a valid ISO 8601 date string" }]
}
```

Error bodies never contain submitted values, database messages, stack traces or other people's data.

| Status | `code` | When |
|---|---|---|
| 400 | `bad_request` | Malformed JSON or parameters |
| 401 | `authentication_required` | Missing, invalid or revoked token; inactive account |
| 403 | `forbidden` | Signed in but lacking the permission, or route without policy |
| 403 | `approval_required` | Needs another authorised person (supervision, director-only) |
| 404 | `not_found` | Missing record **or** no relationship to the patient (existence hiding) |
| 409 | `conflict`, `already_exists`, `time_unavailable`, `invalid_status_change`, `record_immutable`, `record_append_only` | State conflicts; `time_unavailable` = the slot was taken (double booking) |
| 412 | `precondition_failed` | `If-Match` does not match the current version |
| 413 | `payload_too_large` | Body over 1 MB |
| 415 | `unsupported_media_type` | Not JSON |
| 422 | `validation_failed` (+ `errors[]`), `rule_violated`, `invalid_reference`, `missing_value`, `account_type_mismatch` | Invalid input |
| 428 | `precondition_required` | `If-Match` missing on an update that needs it |
| 429 | `rate_limited` | Too many requests (`Retry-After` header) |
| 500 | `internal_error` | Unexpected; details only in the server log, under the request id |
| 503 | `service_unavailable`, `retry` | Database unreachable; transaction clash (safe to retry) |

**403 or 404?** A parent or therapist asking about a patient they have no relationship with gets
`404`, the same as for a record that does not exist, so ids cannot be probed. `403` is for
permissions the caller knows they lack (e.g. a front-desk user opening the audit log).

## 3. Conventions for writes

- **Validation:** DTOs with class-validator; unknown fields are refused (`422`), strings are
  length-limited, enums are closed lists.
- **Optimistic concurrency:** editable records return `version` and `ETag: "<version>"`; updates
  send `If-Match: "<version>"` → `412` on mismatch, `428` when missing.
- **Idempotency:** bookings, task submissions, messages and file uploads require
  `Idempotency-Key` (16–128 characters `[A-Za-z0-9_-]`, a UUID is fine). A retry with the same key
  and body returns the stored response for 24 h; the same key with a different body → `422`.
- **Status changes** are explicit actions (`POST /appointments/{id}/confirm`), not `PATCH status`,
  so each one has its own permission, validation and audit entry.
- **Pagination:** `?limit=` (1–100, default 20) and `?cursor=` → `{ "items": [...], "nextCursor": "…" | null }`.

## 4. Files

`POST /files/uploads {purpose, contentType, byteSize, patientId?}` → `{attachmentId, uploadUrl}`
(signed PUT, 5 minutes) → client uploads → `POST /files/{id}/complete` → scan → the attachment
becomes usable. Downloads: `GET /files/{id}/download-url` → signed GET URL (≤ 5 minutes) after the
owning record is authorised. Objects are never public. Purposes, types and limits:
`03-database-schema.md` (attachments) and the `files.max_bytes` setting.

## 5. Endpoint plan

Permission keys are those of `05-permissions.md`. "Relationship" is the data check made in the
service (deny → `404`). `IK` = `Idempotency-Key` required; `SU` = step-up (sign-in within 5 minutes).

### M01 · implemented

| Method and path | Policy | Notes |
|---|---|---|
| GET /health/live | Public | `{ "status": "ok" }` while the process runs |
| GET /health/ready | Public | `200` when the database answers, else `503 service_unavailable` |

### M02 · Authentication and accounts

| Method and path | Policy | Relationship / notes | Req. |
|---|---|---|---|
| POST /auth/register-parent | Identity token only (new policy, see §6) | Creates user, parent profile and consent records | AUTH-01 |
| POST /auth/accept-invitation | Identity token only | Token from the email; email must match | AUTH-03 |
| GET /me | AuthenticatedOnly | `{ id, accountType, fullName, roles, permissions, mfaEnrolled, pendingConsents }`; the app routes on `accountType` | AUTH-06 |
| PATCH /me | profile.manage_own | Name, language | PAR-13 |
| POST /me/consents | profile.manage_own | Accept the current versions | AUTH-14 |
| POST /me/sign-out-everywhere | AuthenticatedOnly | Revokes refresh tokens, sets `tokens_valid_after` | AUTH-07 |
| POST /me/privacy-requests, GET /me/privacy-requests | privacy.submit_own | | AUTH-13 |
| POST /admin/invitations, GET /admin/invitations, POST /admin/invitations/{id}/revoke | invitations.manage, SU | | AUTH-03 |
| GET /admin/roles | roles.view | | ADM-13 |
| POST /admin/users/{id}/roles, DELETE /admin/users/{id}/roles/{roleKey} | roles.manage, SU | Non-clinical roles | ADM-13 |
| POST /therapist/staff/{userId}/clinical-roles, DELETE … | roles.grant_clinical, SU | Clinical director only | ADM-13 |

The bootstrap of the first super admin and clinical director is a CLI command, not an endpoint (AUTH-05).

### M03 · Dashboards and clinic information

| Method and path | Policy | Relationship / notes | Req. |
|---|---|---|---|
| GET /clinic | Public | Branch, hours, public service list, urgent-help numbers, messaging notice | PAR-14 |
| GET /parent/dashboard?patientId= | children.view_own | Verified guardian; counts are activity counts, never progress scores | PAR-01 |
| GET /therapist/dashboard | patients.view_assigned | Assigned patients only | THR-01 |
| GET /admin/dashboard | patients.view_admin | Aggregates only, no clinical content | ADM-01 |
| GET /announcements | AuthenticatedOnly | Published, for the caller's audience | ADM-12 |

### M04 · Clinic management

| Method and path | Policy | Relationship / notes | Req. |
|---|---|---|---|
| POST /parent/children | children.register | Prospective patient + pending guardian link | PAR-03 |
| GET /parent/children, GET /parent/children/{patientId} | children.view_own | Pending links show status only; details need a verified link | PAR-04 |
| GET /parent/children/{patientId}/care-team | children.view_own | Verified guardian; work contact details are never included | PAR-07, COM-08 |
| GET /directory/employees, GET /directory/employees/{id} | directory.view | Approved profiles only | PAR-08 |
| GET /therapist/patients, GET /therapist/patients/{patientId} | patients.view_assigned | Active assignment and approved clinical access | THR-02, THR-03 |
| PATCH /therapist/profile | profile.manage_own | Goes live after admin approval | THR-12 |
| POST /therapist/clinical-access/{therapistProfileId}/approve, …/revoke | clinical_access.approve | Clinical director | — |
| GET, POST /admin/patients; GET, PATCH /admin/patients/{id}; POST /admin/patients/{id}/activate, …/hold, …/discharge, …/readmit, …/archive | patients.view_admin / patients.manage | Administrative fields only | ADM-02 |
| GET /admin/guardian-links; POST /admin/guardian-links/{id}/verify, …/reject, …/revoke; PATCH /admin/guardian-links/{id} (flags) | guardians.verify | Method and note required | ADM-03 |
| GET /admin/parents/{id}; POST /admin/parents/{id}/suspend, …/reactivate, …/deactivate | parents.manage | | ADM-03 |
| /admin/employees (+ credentials, services, directory approval) | employees.manage | | ADM-04 |
| POST /admin/assignments; POST /admin/assignments/{id}/end, …/transfer | assignments.manage | | ADM-05 |
| GET, POST, PATCH /admin/services | services.manage | Durations and fees only from the clinic | ADM-07 |
| /admin/settings, /admin/branches/{id}/hours, /admin/holidays | settings.manage | | ADM-15 |
| GET /admin/audit-logs | audit.view (export: SU) | Each search is itself audited | ADM-14 |

### M05 · Appointments

| Method and path | Policy | Relationship / notes | Req. |
|---|---|---|---|
| GET /appointments/slots?serviceId=&therapistId=&from=&to=&patientId= | appointments.book_own or appointments.manage_assigned or appointments.manage_all | Computed in Asia/Kolkata | APT-02 |
| POST /parent/appointments | appointments.book_own, IK | `can_book`; created `pending` with a hold | APT-01 |
| GET /parent/appointments?patientId=&when=upcoming\|past | appointments.view_own | Verified guardian | PAR-06 |
| POST /parent/appointments/{id}/cancel, …/reschedule-request | appointments.cancel_own | Within the cut-off (D4) | APT-06 |
| GET /therapist/appointments?from=&to= | appointments.manage_assigned | Own agenda | THR-07 |
| POST /therapist/appointments | appointments.manage_assigned, IK | Assigned patients | THR-07 |
| POST /therapist/appointments/{id}/check-in, …/start, …/complete, …/no-show | appointments.manage_assigned | | APT-10 |
| GET, POST /admin/appointments; POST /admin/appointments/{id}/confirm, …/decline, …/cancel, …/reschedule, …/check-in, …/no-show | appointments.manage_all | Reasons required for clinic cancellations | ADM-06 |
| GET, POST /admin/waitlist; POST /admin/appointment-series | appointments.manage_all | | APT-07, APT-08 |
| GET, PUT /therapist/availability; POST /therapist/availability-exceptions | availability.manage_own | | THR-11 |
| /admin/therapists/{id}/availability | availability.manage_all | | ADM-04 |

### M06 · Plans, tasks, notes, files

| Method and path | Policy | Relationship / notes | Req. |
|---|---|---|---|
| GET, POST /therapist/patients/{patientId}/plans; PATCH /therapist/plans/{id}; POST /therapist/plans/{id}/activate, …/review, …/pause, …/resume, …/complete, …/archive | plans.manage (approval: plans.approve or supervision.review) | Assignment; supervision rule | THR-04 |
| GET /therapist/plans/{id}/revisions | plans.manage | | TASK-10 |
| POST /therapist/patients/{patientId}/tasks; PATCH /therapist/tasks/{id}; POST /therapist/tasks/{id}/assign, …/cancel, …/complete | tasks.manage | Assignment; approved resources only | THR-05 |
| GET /therapist/review-queue; POST /therapist/occurrences/{id}/feedback | tasks.review | Assignment | THR-06 |
| GET /parent/tasks?patientId=&status=&therapistId=&from=&to=; GET /parent/occurrences/{id} | tasks.view_own | Verified guardian | PAR-05 |
| POST /parent/occurrences/{id}/submissions | tasks.submit_own, IK | Verified guardian; append-only | TASK-05 |
| GET, POST /therapist/patients/{patientId}/notes; PATCH /therapist/notes/{id}; POST /therapist/notes/{id}/sign, …/amendments | notes.write (care-team notes: notes.read_care_team) | Clinical access; author-only by default | THR-09 |
| POST /therapist/break-glass; POST /therapist/break-glass/{id}/end | break_glass.use | Reason; time-boxed; every read audited | THR-14 |
| GET /resources; POST /therapist/resources; POST /therapist/resources/{id}/approve | resources.create / resources.approve | | THR-05 |
| GET /admin/task-aggregates | tasks.view_aggregates | Counts only; groups < 5 suppressed | ADM-08 |
| POST /files/uploads; POST /files/{id}/complete; GET /files/{id}/download-url | files.upload | Per purpose and owning record | §4 |

### M07 · Communication, reports, privacy

| Method and path | Policy | Relationship / notes | Req. |
|---|---|---|---|
| GET, POST /conversations; GET /conversations/{id}/messages; POST /conversations/{id}/messages; POST /conversations/{id}/read | messages.use (send: IK) | Participant rules of `03-database-schema.md` | COM-01, COM-02 |
| POST /messages/{id}/hide | new permission, see §6 | Content kept for the record | COM-02 |
| POST /escalations | escalations.raise | | COM-04 |
| GET /therapist/escalations; POST …/{id}/acknowledge, …/resolve | escalations.handle_clinical | Clinical director | THR-13 |
| GET /admin/escalations; POST …/{id}/acknowledge, …/resolve | escalations.handle_admin | | ADM-16 |
| GET /notifications; POST /notifications/{id}/read; POST /notifications/read-all | notifications.view_own | Own only | PAR-11 |
| PUT /me/notification-preferences; POST /me/devices; DELETE /me/devices/{id} | profile.manage_own | | COM-07 |
| POST /therapist/patients/{patientId}/reports; PATCH /therapist/reports/{id}; POST /therapist/reports/{id}/approve, …/reopen, …/release, …/withdraw | reports.manage / reports.approve / reports.release | Assignment; supervision rule | THR-08 |
| GET /parent/children/{patientId}/reports; GET /parent/reports/{id} | reports.view_released_own | `can_view_clinical_reports`; released only | PAR-09 |
| GET /parent/children/{patientId}/progress | reports.view_released_own | Attendance, activity history, parent-visible goals; no percentages | PAR-09 |
| /admin/announcements (+ publish, withdraw) | announcements.manage | | ADM-12 |
| /admin/privacy-requests, /admin/legal-holds | privacy_requests.manage | | ADM-16 |
| /admin/consent-documents (+ publish, retire) | consents.manage | Placeholders cannot be published in production | ADM-15 |

### M08 · Billing and analytics

| Method and path | Policy | Relationship / notes | Req. |
|---|---|---|---|
| GET /parent/invoices; GET /parent/invoices/{id} | billing.view_own | `can_manage_billing` | PAR-12 |
| /admin/invoices, /admin/payments, /admin/refunds | billing.manage / billing.view_all | Online payment disabled until D14 | ADM-10 |
| GET /admin/analytics/… | analytics.view | Groups < 5 suppressed | ADM-11 |

## 6. Design items to settle in the named milestone

| Item | Proposal | Milestone |
|---|---|---|
| Endpoints used before an account exists (register, accept invitation) | A fourth policy, `@IdentityTokenOnly()`: a valid token whose subject has no `users` row yet. Nothing else may use it. | M02 |
| Who hides messages | New permission `messages.moderate` for `clinic_admin` and `clinical_director` (new migration; update `05-permissions.md` and the catalogue test). | M07 |
| Rate limits | Per user and per IP; stricter on `/auth/*`, booking, uploads; `429` with `Retry-After`. | M02 |
| Step-up | Check the token's `auth_time` ≤ 5 minutes on SU routes; answer `401` with `code: reauthentication_required`. | M02 |
| Consent gate | While `/me` lists pending consents, every other endpoint except `/me*` and `/auth/*` answers `403 consent_required`. | M02 |
