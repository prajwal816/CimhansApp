# 03 · Database schema

The SQL in `database/migrations/` is the source of truth. This document explains it; if the two
disagree, the SQL wins and this document must be corrected in the same change.

Status: **implemented and tested in M01-A** (55 tables in 9 migrations; 80 database tests in
`backend/test/database/`, passing on PGlite). Not yet run on PostgreSQL 17: the CI job
`backend-postgres` does that on the first push.

## 1. Conventions

| Topic | Rule |
|---|---|
| Engine | PostgreSQL 17 in production (Cloud SQL). PGlite 0.6.3 (PostgreSQL 19 in WebAssembly) locally and in tests: write only PostgreSQL 17 SQL. |
| Keys | `uuid` primary keys (`gen_random_uuid()`); `audit_logs` uses a `bigint` identity. |
| Time | Instants are `timestamptz`, stored and compared in UTC (sessions run with `TimeZone=UTC`). Calendar dates are `date` in clinic time: use `clinic_today()`, never `current_date`. Weekly availability is `timerange` in clinic local time (Asia/Kolkata). |
| Money | Integer paise (`fee_paise integer`); no floating-point columns anywhere (tested). |
| Text | Every free-text column has a length `CHECK`. |
| Deletion | Records are closed or archived through their status, not deleted (`forbid_delete`, CH002). |
| Concurrency | `version integer` incremented by `bump_version()` on: appointments, therapy_plans, therapy_tasks, task_occurrences, clinical_notes, progress_reports. The API updates `where id = $1 and version = $2`. |
| Actor | The API sets `app.actor_user_id` (and optionally `app.change_reason`) with `set_config(…, true)` at the start of each transaction; history triggers read them. Unset = system job. |
| Patient numbers | `CIM-YYYY-NNNNNN`, assigned on activation from one sequence (the year is the activation year; the counter never resets). |
| Naming | Tables plural snake_case; triggers `<table>_<purpose>`; rule functions `check_<table>()`. |

## 2. Error codes raised by the database

Standard codes: `23505` unique, `23P01` exclusion (double booking), `23503` foreign key, `23514`
check, `23502` not null. Custom codes from rule triggers:

| Code | Meaning | API answer (`database-error-mapper.ts`) |
|---|---|---|
| CH001 | Append-only table: update, delete or truncate refused | 409 `record_append_only` |
| CH002 | Immutable value or record (signed note, released report, published consent text, …) | 409 `record_immutable` |
| CH003 | Account type does not fit (role, permission, profile or actor of the wrong type) | 422 `account_type_mismatch` |
| CH004 | Invalid status transition or initial status | 409 `invalid_status_change` |
| CH005 | Approval rule violated (supervision, two-person rule, director-only action) | 403 `approval_required` |
| CH006 | No qualifying relationship to the patient | 404 `not_found` (existence hiding) |

These are defence in depth: the API authorises first, so a CH code reaching the API means an API
check is missing (log it as a bug), while the user still gets a safe answer.

## 3. Helper functions

| Function | Purpose |
|---|---|
| `clinic_today()` | Today's date in Asia/Kolkata. |
| `current_actor_id()` | `app.actor_user_id` as uuid, or null. |
| `assert_account_type(user, types[], context)` | CH003 unless the user exists with one of the types (null user passes). |
| `assert_transition(entity, id, from, to, map jsonb)` | CH004 unless `to` is listed for `from` in the map. |
| `is_verified_guardian(user, patient, capability)` | Active parent with a verified, currently valid link; capability `book`, `view_clinical_reports`, `message`, `manage_billing` or null (any). Unknown capability → false. |
| `has_active_assignment(user, patient)` | Active therapist account, approved and unrevoked clinical access, active assignment covering today. |
| `has_clinical_access(user, patient)` | Active assignment, or an open break-glass session of an active clinical director. |
| `is_active_clinical_director(user)` | Holds the `clinical_director` role with an active account and approved clinical access. |
| `can_approve_clinical_material(user)` | Clinical supervisor or active clinical director (resources). |
| `assert_clinical_approval(author_profile, approver)` | Supervised author: the supervisor or a director approves, never the author. Unsupervised author: self-approval allowed. Otherwise CH005. |
| `therapist_user_id(profile)` | User id behind a therapist profile. |
| `next_patient_number()` | Next `CIM-YYYY-NNNNNN`. |

## 4. Tables

### 0002 · Organisation and identity

| Table | Purpose and key rules |
|---|---|
| clinic_branches, branch_hours, clinic_holidays | Branches (time zone per branch), weekly opening hours, closures. |
| users | One row per sign-in account. `account_type` (parent, therapist, admin) never changes; statuses per PRD §7.7; never deleted. Email unique case-insensitively. |
| roles, permissions, role_permissions | The access catalogue (0009). A permission can only be granted to roles of the account types it allows (CH003); narrowing a permission that roles of another type hold is refused. |
| user_roles | Users hold only roles of their own type (CH003); nobody grants themselves a role (CH005); `clinical_supervisor` and `clinical_director` only by an active clinical director (CH005); other roles by an admin. |
| system_settings | Policy values as JSON (booking, reminders, files, break-glass, …); clinic-wide (`branch_id` null) or per branch. |

### 0003 · People

| Table | Purpose and key rules |
|---|---|
| parent_profiles | Parent details for a parent account. |
| patient_profiles | Children and adult clients. Start `prospective`; a minor is activated only with a verified guardian (CH006); never deleted. |
| guardian_relationships | Parent ↔ patient link with per-capability flags (`can_book`, `can_view_clinical_reports`, `can_message`, `can_manage_billing`); starts `pending`; verified only by admin staff with a method; never deleted. |
| employee_profiles | Staff records (directory category, work contact details never shown to parents). |
| employee_credentials | Professional registrations and their verification. |
| therapist_profiles | Clinical access is approved by the clinical director (or the one-time bootstrap); supervision link for trainees. |
| invitations | Staff invitations: token hash only, single use, expiry ≤ 168 h (default setting 72 h). |

### 0004 · Services and scheduling

| Table | Purpose and key rules |
|---|---|
| services | Catalogue in four divisions. `bookable_by_parent` requires a duration and a clinical service; seeded with no durations, no fees and nothing bookable (decision D5). |
| employee_services | Which staff offer which service. |
| patient_service_enrollments | Services a patient is enrolled in. |
| therapist_assignments | Who treats whom (per service); one active row per patient–therapist–service; ended, never deleted. |
| availability | Weekly rules; overlapping rules for the same therapist and weekday are refused (exclusion constraint). |
| availability_exceptions | Leave and blocked time. |
| appointment_series | Recurring bookings made by staff. |
| appointments | See §6. Insert rules: status `pending` or `confirmed`; the booking channel matches the account; parents book only `pending`, only as verified guardians with `can_book`, only parent-bookable services (and `bookable_for_prospective` for prospective patients); therapists book only assigned patients; the therapist has approved clinical access and offers the service; the patient is not discharged or archived. |
| appointment_history | Append-only status history written by a trigger, with actor and reason. |
| waitlist_entries | Waiting list per service, optionally per therapist. |

### 0005 · Files and resources

| Table | Purpose and key rules |
|---|---|
| attachments | Metadata of private objects. Storage key `purpose/YYYY/MM/<uuid>` (no names); content-type allow-list; ≤ 50 MiB; ownership never changes. |
| resources | Library of activity materials; drafts by therapists; approved by a supervisor or the clinical director (CH005). |

### 0006 · Clinical care

| Table | Purpose and key rules |
|---|---|
| break_glass_sessions | Clinical director only (CH005); reason required; at most 4 hours; can only be ended, once; never deleted. |
| therapy_plans | Created by the responsible, assigned therapist (CH006); approval per §3; `parent_summary` (may be shown to guardians) separate from `internal_observations` (never shown); frozen once completed or archived (CH002). |
| therapy_plan_goals | Change only while the plan is open; deleted only while it is a draft. |
| therapy_plan_revisions | Append-only full snapshot (plan + goals) after every change, with transaction id. |
| therapy_tasks | Home activities. Created by an assigned therapist; plan and goal must match the patient; only drafts can be deleted. |
| task_resources | Only approved resources can be linked (CH005). |
| task_occurrences | One row per due date of a task; never deleted. |
| task_submissions | Append-only. From a verified guardian only (CH006); not to reviewed or cancelled occurrences (CH004); a correction refers to the same occurrence. |
| task_submission_attachments | Append-only links to attachments. |
| task_feedback | Append-only; written by an assigned therapist (CH006). |
| clinical_notes | Default visibility `author_only` (D13). Written only with clinical access (CH006); signed notes never change or disappear (CH002); amendments refer to a signed note of the same patient (CH003). |
| progress_reports | Content changes only in draft (CH002); approval per §3; released by an assigned therapist; withdrawn by an assigned therapist or the director. |

### 0007 · Communication

| Table | Purpose and key rules |
|---|---|
| conversations | `guardian_therapist`, `guardian_support`, `care_team`; closed, never deleted. |
| conversation_participants | Guardians: never in care-team conversations, need `can_message`. Therapists: assigned, never in support conversations. Support staff (admin): only in support conversations. Rows change only for read state, mute or leaving. |
| messages | Never edited or deleted (CH001/CH002); hidden once by a moderator, content kept. The sender must be an active participant of an open conversation **and still qualify** (guardian with `can_message`, assigned therapist) when sending (CH006). |
| message_attachments | Append-only; only available attachments uploaded by the sender for the same patient. |
| escalations | Raised by staff (CH003). Clinical and safeguarding escalations are handled by an active clinical director (CH005), others by admin staff. |
| announcements | Admin only; never contain patient information. |
| notifications | In-app title/body plus push text restricted to a fixed list of generic phrases (`CIMHANS Care` / `You have a new update.` …); `link_path` contains ids only. |
| user_devices | FCM tokens, one row per token. |
| notification_preferences | Per category; account and security notices cannot be switched off. |

### 0008 · Compliance and audit

| Table | Purpose and key rules |
|---|---|
| consent_documents | Versioned texts per kind and language; `is_placeholder` (D9); one published version per kind and language; published text never changes. |
| consent_records | Append-only grants and withdrawals; granted only to published documents (CH004); consent for a patient only from that patient's guardians (CH006); paper consent recorded by admin staff. |
| privacy_requests | Access, correction, erasure, account deletion, consent withdrawal, grievance, nomination; handled by admin staff. |
| legal_holds | Placed and released (once) by admin staff; never deleted. |
| audit_logs | Append-only including truncate; no foreign keys on `entity_id` / `patient_id` (denied requests may name ids that do not exist); `details` must be a JSON object. |
| idempotency_keys | `(user_id, key)` with a SHA-256 request hash and the stored response, 24 h. |

### 0009 · Access catalogue

58 permissions, 8 roles, 103 grants. The matrix and its rationale are in `05-permissions.md`;
`test/database/access-catalog.spec.ts` keeps the database, the API's permission keys and that
document in step.

### 0010 · Authentication (M02)

No new tables: which consent documents an account must accept before using the app.

| Function | Purpose |
|---|---|
| `current_required_consent_documents(language)` | The published version of each required kind (privacy notice, terms of use; D9) in the language, else the English one. A kind with nothing published requires nothing; the API then refuses to create accounts (`503 registration_unavailable`). The kinds must match the API's `ACCOUNT_CONSENT_KINDS` (database test). |
| `pending_consent_documents(user)` | The required documents, in the user's preferred language, that the user has not accepted in their current version, or withdrew afterwards. The API's consent gate and `GET /me` use it. |

Per-child consents (treatment and others) are not account documents. They were planned for
M04 but wait for the clinic's texts (D9) and the question of who records paper consent
(`05-permissions.md` §7).

### 0011 · Clinic management (M04)

| Item | Purpose |
|---|---|
| `version` on employee_profiles, patient_profiles, services, clinic_branches, guardian_relationships | Optimistic concurrency: `bump_version()` raises it on every update; the API updates `where version = $expected` and answers `412` otherwise (`04-api-spec.md` §3). |
| employee_profile_changes | A therapist's proposed directory profile (biography, years of experience, consultation languages, specialisations), applied only when an admin approves it (THR-12). One pending proposal per employee (partial unique index); submitted by the employee's own account, decided only by an admin account (CH003/CH005); decided and withdrawn proposals never change (CH002); a rejection needs a note; never deleted. `text_items_valid()` checks the specialisations (trimmed, 2–60 characters, at most 12). |
| Therapist assignment lifecycle | Assignments start `active` and only for patients who are active or on hold (CH004); `active` → `ended` only; an ended assignment never changes, and patient, therapist, service, start and assigner never change (CH002): a transfer ends one and creates another, so the history is complete. One active assignment per therapist, patient and service stays the unique index of 0006. |
| `check_patient_assignments_closed` | A patient is discharged or archived only after every active assignment has ended (CH004; API `409 active_assignments`). |
| Therapist profiles for clinical employees | Created, without clinical access, for clinical employees with a therapist account or no account yet (M02's invitation acceptance did not create them). Only the clinical director approves access. |
| `audit_logs_action_idx` | Audit searches by action, newest first (ADM-14). |

### 0012 · Archiving registrations (M04)

The 0003 check required a patient number for every status but prospective, so a registration that
was never activated (a duplicate or withdrawn one, PRD §7.6) could not be archived. Now: a
prospective patient has no number; an activated patient keeps the number for life; an archived
record that was never activated has neither a number nor an activation time.

## 5. State machines

Enforced by `assert_transition` in each table's rule trigger. The product meaning of each is in
PRD §7; the maps here are copied from the SQL.

| Record | Map |
|---|---|
| users | `{"pending_verification": ["active", "deactivated"], "active": ["suspended", "deactivated"], "suspended": ["active", "deactivated"]}` |
| patient_profiles | `{"prospective": ["active", "archived"], "active": ["on_hold", "discharged"], "on_hold": ["active", "discharged"], "discharged": ["active", "archived"]}` |
| guardian_relationships | `{"pending": ["verified", "rejected"], "verified": ["revoked"]}` |
| therapist_assignments (0011) | `{"active": ["ended"]}` |
| employee_profile_changes (0011) | `{"pending": ["approved", "rejected", "withdrawn"]}` |
| appointments | `{"pending": ["confirmed", "cancelled", "rescheduled"], "confirmed": ["checked_in", "cancelled", "rescheduled", "no_show"], "checked_in": ["in_progress", "cancelled"], "in_progress": ["completed"]}` |
| attachments | `{"pending_upload": ["scanning", "deleted"], "scanning": ["available", "rejected"], "available": ["deleted"], "rejected": ["deleted"]}` |
| resources | `{"draft": ["approved", "retired"], "approved": ["retired"]}` |
| therapy_plans | `{"draft": ["active", "archived"], "active": ["under_review", "paused", "completed"], "under_review": ["active", "completed"], "paused": ["active", "completed"], "completed": ["archived"]}` |
| therapy_tasks | `{"draft": ["assigned", "cancelled"], "assigned": ["in_progress", "completed", "cancelled"], "in_progress": ["completed", "cancelled"]}` |
| task_occurrences | `{"assigned": ["submitted", "completed", "overdue", "cancelled"], "overdue": ["submitted", "completed", "cancelled"], "submitted": ["reviewed", "needs_revision", "cancelled"], "needs_revision": ["submitted", "completed", "cancelled"]}` |
| clinical_notes | `{"draft": ["signed"]}` |
| progress_reports | `{"draft": ["approved"], "approved": ["draft", "released"], "released": ["withdrawn"]}` |
| escalations | `{"open": ["acknowledged", "resolved"], "acknowledged": ["resolved"]}` |
| announcements | `{"draft": ["published", "withdrawn"], "published": ["expired", "withdrawn"]}` |
| consent_documents | `{"draft": ["published"], "published": ["retired"]}` |
| privacy_requests | `{"submitted": ["in_review", "rejected", "withdrawn"], "in_review": ["completed", "rejected", "withdrawn"]}` |

Most tables also refuse a non-initial status on insert (CH004).

## 6. Double booking

Two exclusion constraints on `appointments` (btree_gist) refuse overlapping **active** appointments
(`pending`, `confirmed`, `checked_in`, `in_progress`) for the same therapist or the same patient,
using half-open ranges `[starts_at, ends_at)` so back-to-back sessions are allowed. A clash fails
with `23P01` → 409 `time_unavailable`. Rescheduling inserts the new appointment and marks the old
one `rescheduled` in one transaction; `rescheduled_to_id` is a deferred foreign key for that reason.

## 7. Append-only and protected records

| Protection | Tables |
|---|---|
| Append-only (insert only; CH001) | appointment_history, audit_logs, consent_records, task_submissions, task_submission_attachments, task_feedback, therapy_plan_revisions, message_attachments |
| Insert, then one permitted change (CH001 on delete; CH002 otherwise) | messages (hide once), break_glass_sessions (end once) |
| Never deleted (CH002) | users, patient_profiles, guardian_relationships, therapist_assignments, employee_profile_changes, appointments, therapy_plans, task_occurrences, conversations, conversation_participants, escalations, consent_documents, privacy_requests, legal_holds |
| Deleted only while draft | therapy_tasks, therapy_plan_goals (draft plan), clinical_notes, progress_reports |

`TRUNCATE` is also blocked (statement trigger, CH001) on appointment_history, audit_logs,
break_glass_sessions, consent_records, messages, task_feedback, task_submissions and
therapy_plan_revisions. Triggers are defence in depth, not a permission system: the application's
database role must not have TRUNCATE, ALTER, DROP or trigger-disabling privileges in deployed
environments (M10).

## 8. Seeds

| Folder | Content | Where |
|---|---|---|
| `database/seed/reference/` | The Nizampet branch (address to confirm, D15), opening hours (D15), the 16 services CIMHANS lists, **without** durations or fees and not bookable (D5), and policy settings with the D4 defaults. 0003 (M04): the training and research programmes of CIMHANS's service structure as non-clinical, never-bookable catalogue entries without durations, fees or descriptions (names to confirm, D5). Idempotent; never overwrites what the clinic changed. | Every environment |
| `database/seed/dev/` | Fictional people (`Sample …`, `@example.com`, no phone numbers) and records that pass through every rule. Durations in this file are development values, not clinic policy. 0004 (M04): an employee without an account, a published non-clinical profile, directory specialisations and a profile change waiting for approval. | `local`, `test`, `staging` only: refused by the CLI and again by the SQL itself |

Seed history is kept in `schema_seeds` with namespaced keys (`reference/…`, `dev/…`).

## 9. Changing the schema

1. Add `database/migrations/NNNN_short_name.sql` with the next number. **Never edit an applied
   migration**: the runner compares SHA-256 checksums and stops if one changed.
2. Each file runs in one transaction under an advisory lock; keep it re-runnable only in that sense.
3. Add or update rule tests in `backend/test/database/` (positive and negative case for every rule).
4. Update this document, PRD §7 if a lifecycle changes, and `05-permissions.md` if the catalogue
   changes (a test compares them).
5. Before the first deployment (M10), migrations `0001`–`0010` may still be edited, because no
   environment holds data; from then on, only new files.

## 10. Not yet in the schema

| Item | Milestone |
|---|---|
| Billing (invoices, line items, payments, refunds, packages) | M08 |
| Job queue tables (created by pg-boss itself) | M05 |
| Notification templates per language | M07 |
| Retention schedules per record type (D10) | M07 |
| Database roles and grants for deployed environments (least privilege) | M10 |
