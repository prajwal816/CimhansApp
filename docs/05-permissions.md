# 05 · Permissions

Who may do what in CIMHANS Care. The catalogue is implemented in
`database/migrations/0009_access_catalog.sql`; `backend/test/database/access-catalog.spec.ts`
fails if the database, `backend/src/core/auth/permissions.ts` and the matrix below drift apart.
Roles and their holders are decision **D11** (`00-plan-review.md`): the matrix is the proposal
until CIMHANS confirms it.

## 1. Three layers, all enforced on the server

1. **Account type**: `parent`, `therapist` or `admin`. Chosen when the account is created and never
   changed (database trigger). A person who is both a parent and an employee has two accounts.
   There is no role switcher in the app.
2. **Roles → permissions**: the matrix in §3. The API checks permissions on every route
   (`@RequirePermissions`); a route without a declared policy is refused.
3. **Relationships**: which patient. Checked in the service for every patient-scoped request, and
   again by database triggers on writes:
   - parents: a **verified**, currently valid guardian link, with the capability flag the action
     needs (`can_book`, `can_view_clinical_reports`, `can_message`, `can_manage_billing`);
   - therapists: an **active assignment** to the patient **and** clinical access approved by the
     clinical director;
   - supervisors: the plans and reports of their supervisees;
   - clinical director: additionally, a time-boxed, audited **break-glass** session for an
     unassigned patient.

   A missing relationship is answered `404`, exactly like a missing record.

   As implemented in M04: a parent's child pages need a verified link valid today (a pending,
   rejected or revoked link shows only the request's status, never the child's details), and a
   changed flag, an ended assignment, revoked clinical access or a revoked link applies to the
   next request. Therapists reach a patient only through `has_active_assignment` (an active
   assignment that has started, an active account and approved, unrevoked clinical access);
   supervisors and the clinical director get no wider access yet: supervision and break-glass
   come with the clinical records (M06).

Hiding a button in the app is never the control; the app hides what the server would refuse.

## 2. Roles

| Role | Account type | Granted by | Holder (proposal, D11) |
|---|---|---|---|
| `parent` | parent | Registration (automatic) | Parents, legal guardians, authorised family caregivers |
| `therapist` | therapist | Admin, via invitation | All clinical staff |
| `clinical_supervisor` | therapist | Clinical director only | Senior clinicians who supervise trainees |
| `clinical_director` | therapist | Clinical director only (the first one by the bootstrap command) | The clinical head |
| `front_desk` | admin | Admin | Reception |
| `clinic_admin` | admin | Admin | Clinic operations / management |
| `billing_officer` | admin | Admin | Accounts |
| `super_admin` | admin | Admin (the first one by the bootstrap command) | Security and compliance administrator; not a day-to-day account |

Nobody can grant a role to themselves. Elevated clinical roles add to `therapist`; a supervisor or
director also holds `therapist`.

**Granting and revoking (implemented in M02).** Every change needs a sign-in within the last 5
minutes and is audited (`role.grant`, `role.revoke`).

| Roles | Endpoint | Who |
|---|---|---|
| `therapist`, `front_desk`, `clinic_admin`, `billing_officer`, `super_admin` | `POST /admin/users/{userId}/roles`, `DELETE …/{roleKey}` | `roles.manage` (`super_admin`) |
| `clinical_supervisor`, `clinical_director` (`grant_requires_clinical_director`) | `POST /therapist/staff/{userId}/clinical-roles`, `DELETE …/{roleKey}` | `roles.grant_clinical`, and an active clinical director (checked by the API; grants also by a database rule) |
| `parent` | none | Only registration grants it |

Refused, in this order: unknown user (`404`); unknown role (`422 invalid_reference`, `404` when
revoking); a role of the other endpoint (`422 role_not_grantable`); one's own roles
(`403 approval_required`); a role of another account type (`422 account_type_mismatch`); a
deactivated account (`409 account_deactivated`); a clinical role for a therapist whose clinical
access is not approved (`409 clinical_access_not_approved`); a role already held (`409
already_exists`). Because nobody can change their own roles, the last holder of a role can never
be removed. Invitations (`invitations.manage`) give a new staff account its first role; the very
first super admin and clinical director come from the one-time bootstrap command (AUTH-05), whose
grants are recorded as system grants (`granted_by` null).

## 3. Matrix

Generated from the migrated database. "Allowed account types" is enforced by the database: a
permission can never be granted to a role of another type, so **no admin or parent role can hold a
clinical permission**, now or by a later mistake.

| Permission | Allowed account types | `parent` | `therapist` | `clinical_supervisor` | `clinical_director` | `front_desk` | `clinic_admin` | `billing_officer` | `super_admin` |
|---|---|:-:|:-:|:-:|:-:|:-:|:-:|:-:|:-:|
| `profile.manage_own` — View and edit own profile, language, notification preferences and security settings | parent, therapist, admin | ✓ | ✓ |  |  | ✓ | ✓ | ✓ | ✓ |
| `directory.view` — View approved employee directory profiles | parent, therapist, admin | ✓ | ✓ |  |  | ✓ | ✓ | ✓ | ✓ |
| `messages.use` — Take part in conversations the user belongs to | parent, therapist, admin | ✓ | ✓ |  |  | ✓ | ✓ | ✓ | ✓ |
| `notifications.view_own` — View own notifications | parent, therapist, admin | ✓ | ✓ |  |  | ✓ | ✓ | ✓ | ✓ |
| `privacy.submit_own` — Submit privacy requests about own data | parent, therapist, admin | ✓ | ✓ |  |  | ✓ | ✓ | ✓ | ✓ |
| `files.upload` — Upload files for a permitted purpose (checked per purpose) | parent, therapist, admin | ✓ | ✓ |  |  | ✓ | ✓ | ✓ | ✓ |
| `children.register` — Register a child as a prospective patient | parent | ✓ |  |  |  |  |  |  |  |
| `children.view_own` — View linked children's administrative details | parent | ✓ |  |  |  |  |  |  |  |
| `appointments.book_own` — Request appointments for linked children (needs can_book) | parent | ✓ |  |  |  |  |  |  |  |
| `appointments.view_own` — View linked children's appointments | parent | ✓ |  |  |  |  |  |  |  |
| `appointments.cancel_own` — Cancel or ask to reschedule within the clinic's policy | parent | ✓ |  |  |  |  |  |  |  |
| `tasks.view_own` — View home activities of linked children | parent | ✓ |  |  |  |  |  |  |  |
| `tasks.submit_own` — Submit activity completion, observations and questions | parent | ✓ |  |  |  |  |  |  |  |
| `reports.view_released_own` — View released progress reports (needs can_view_clinical_reports) | parent | ✓ |  |  |  |  |  |  |  |
| `billing.view_own` — View own invoices and receipts (needs can_manage_billing) | parent | ✓ |  |  |  |  |  |  |  |
| `patients.view_assigned` — View records of assigned patients | therapist |  | ✓ |  |  |  |  |  |  |
| `plans.manage` — Create and edit therapy plans for assigned patients | therapist |  | ✓ |  |  |  |  |  |  |
| `plans.approve` — Approve therapy plans (own work only when not supervised) | therapist |  | ✓ |  |  |  |  |  |  |
| `tasks.manage` — Create, assign and cancel home activities | therapist |  | ✓ |  |  |  |  |  |  |
| `tasks.review` — Review activity submissions and give feedback | therapist |  | ✓ |  |  |  |  |  |  |
| `notes.write` — Write and sign clinical notes | therapist |  | ✓ |  |  |  |  |  |  |
| `notes.read_care_team` — Read notes shared with the care team of assigned patients | therapist |  | ✓ |  |  |  |  |  |  |
| `reports.manage` — Draft progress reports | therapist |  | ✓ |  |  |  |  |  |  |
| `reports.approve` — Approve progress reports (own work only when not supervised) | therapist |  | ✓ |  |  |  |  |  |  |
| `reports.release` — Release approved reports to guardians and withdraw them | therapist |  | ✓ |  |  |  |  |  |  |
| `availability.manage_own` — Manage own weekly availability and request leave | therapist |  | ✓ |  |  |  |  |  |  |
| `appointments.manage_assigned` — Book and update appointments of assigned patients | therapist |  | ✓ |  |  |  |  |  |  |
| `resources.create` — Add resources to the library as drafts | therapist |  | ✓ |  |  |  |  |  |  |
| `resources.approve` — Approve resources for use in home activities | therapist |  |  | ✓ | ✓ |  |  |  |  |
| `supervision.review` — Review and approve supervisees' plans and reports | therapist |  |  | ✓ | ✓ |  |  |  |  |
| `clinical_access.approve` — Approve or revoke therapists' clinical access | therapist |  |  |  | ✓ |  |  |  |  |
| `roles.grant_clinical` — Grant or revoke the clinical supervisor and clinical director roles | therapist |  |  |  | ✓ |  |  |  |  |
| `break_glass.use` — Open time-limited, audited access to an unassigned patient | therapist |  |  |  | ✓ |  |  |  |  |
| `escalations.handle_clinical` — Handle clinical and safeguarding escalations | therapist |  |  |  | ✓ |  |  |  |  |
| `escalations.raise` — Raise an escalation to the clinical director or clinic administration | therapist, admin |  | ✓ |  |  | ✓ | ✓ |  |  |
| `patients.view_admin` — View administrative details of all patients | admin |  |  |  |  | ✓ | ✓ | ✓ |  |
| `patients.manage` — Register, activate and update patients' administrative details | admin |  |  |  |  | ✓ | ✓ |  |  |
| `guardians.verify` — Verify, reject and revoke guardian links and set their permissions | admin |  |  |  |  | ✓ | ✓ |  |  |
| `parents.manage` — Suspend, reactivate and deactivate parent accounts | admin |  |  |  |  |  | ✓ |  |  |
| `employees.manage` — Manage employee profiles, credentials, services and directory approval | admin |  |  |  |  |  | ✓ |  |  |
| `invitations.manage` — Invite staff and revoke invitations | admin |  |  |  |  |  | ✓ |  | ✓ |
| `assignments.manage` — Allocate, transfer and end therapist assignments | admin |  |  |  |  |  | ✓ |  |  |
| `appointments.manage_all` — Manage all appointments, the waiting list and recurring series | admin |  |  |  |  | ✓ | ✓ |  |  |
| `availability.manage_all` — Manage any therapist's availability and approve leave | admin |  |  |  |  |  | ✓ |  |  |
| `services.manage` — Manage the service catalogue, durations, fees and booking flags | admin |  |  |  |  |  | ✓ |  |  |
| `settings.manage` — Manage branches, hours, holidays and policy settings | admin |  |  |  |  |  | ✓ |  | ✓ |
| `announcements.manage` — Draft, publish and withdraw announcements | admin |  |  |  |  |  | ✓ |  |  |
| `analytics.view` — View aggregate operational analytics (small groups suppressed) | admin |  |  |  |  |  | ✓ |  | ✓ |
| `tasks.view_aggregates` — View aggregate home-activity counts without clinical content | admin |  |  |  |  |  | ✓ |  |  |
| `billing.manage` — Create invoices and record payments and refunds | admin |  |  |  |  |  |  | ✓ |  |
| `billing.view_all` — View all invoices and payments | admin |  |  |  |  |  | ✓ | ✓ |  |
| `roles.view` — View roles and who holds them | admin |  |  |  |  |  | ✓ |  | ✓ |
| `roles.manage` — Grant and revoke non-clinical roles (requires recent sign-in) | admin |  |  |  |  |  |  |  | ✓ |
| `audit.view` — Search the audit log (this access is itself audited) | admin |  |  |  |  |  |  |  | ✓ |
| `privacy_requests.manage` — Handle privacy requests and legal holds | admin |  |  |  |  |  |  |  | ✓ |
| `consents.manage` — Manage consent documents and record paper consent | admin |  |  |  |  |  |  |  | ✓ |
| `users.manage_security` — Force sign-out and deactivate accounts | admin |  |  |  |  |  |  |  | ✓ |
| `escalations.handle_admin` — Handle administrative and technical escalations | admin |  |  |  |  |  | ✓ |  | ✓ |

Totals: parent 15, therapist 20, clinical_supervisor 2, clinical_director 6, front_desk 11,
clinic_admin 24, billing_officer 9, super_admin 16 (103 grants, 58 permissions).

## 4. What each account type can never see

| Account type | Never |
|---|---|
| Parent | Other families' children; anything not yet released (draft reports, unshared goals, internal observations); clinical notes; staff personal phone numbers or emails; any ranking or comparison of children |
| Therapist | Patients without an active assignment (except the clinical director's break-glass session, which is time-boxed and audited); notes another therapist kept author-only |
| Admin | Clinical content of any kind: notes, plans, task content, submissions, reports. Admin views of tasks are aggregate counts; analytics groups smaller than 5 people are suppressed |

## 5. Sensitive actions

| Action | Extra requirement |
|---|---|
| Grant or revoke roles; create or revoke staff invitations; approve or revoke clinical access; export audit logs; suspend, reactivate or deactivate staff accounts; deactivate parent accounts (`contracts/access-policies.md`, column Step-up) | Step-up: sign-in within the last 5 minutes (AUTH-10) |
| Grant `clinical_supervisor` / `clinical_director`; approve clinical access | Active clinical director (database rule) |
| Approve a supervised therapist's plan or report | Their supervisor or the clinical director; never the author (database rule) |
| Break-glass access | Clinical director; written reason; at most 4 hours (setting: 60 minutes); every read audited |
| Search the audit log | `audit.view`; the search itself is audited |

## 6. Changing permissions

1. Add a migration that changes `permissions`, `roles` or `role_permissions` (never edit 0009 once
   deployed).
2. Update `permissions.ts`, the expected matrix in `access-catalog.spec.ts` and this document.
3. Add positive and negative authorisation tests for every affected endpoint.
4. Record the decision (who asked, why) in the pull request.

## 7. Open questions for CIMHANS

| Question | Current state | Milestone |
|---|---|---|
| Who records paper consent at registration? | Needs `consents.manage`, held only by `super_admin`. If the front desk should, add `consents.record_paper` for `front_desk`. Still open after M04, which deferred per-child consents (no clinic texts, D9). | M04 → open |
| Who may hide a message (moderation)? | No permission yet; proposal `messages.moderate` for `clinic_admin` and `clinical_director`. | M07 |
| Should `front_desk` see invoices to answer families' questions? | No (`billing_officer` and `clinic_admin` only). | M08 |
| Who handles technical escalations? | `clinic_admin` and `super_admin` (`escalations.handle_admin`). | M07 |
