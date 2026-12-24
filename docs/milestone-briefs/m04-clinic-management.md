# M04 brief · Clinic, employee, patient and family management

## Goal

The clinic runs its people and relationships in the app: employees and their directory profiles,
families registering children, staff verifying guardians, patients moving through their
lifecycle, therapists allocated to patients per service, the clinical director approving clinical
access, the service catalogue and clinic settings, and the audit log viewer. Every rule is
enforced by the API and the database; the app only reflects it. Acceptance criteria E1–E8 are in
`../08-milestones.md`.

Baseline: M03.5 (branch `m03-5-android-verification`, commit `9247e9f`, PR #7, CI run
51414898702 green), verdict "M03 CONDITIONALLY COMPLETE — REMAINING ITEMS DOCUMENTED". M04 is
built on branch `m04-clinic-management` from that commit; PRs #1–#7 stay open for review.

## Read first

`../01-prd.md` (PAR-03, PAR-04, PAR-07, PAR-08, THR-02, THR-03, THR-12, ADM-02 to ADM-05, ADM-07,
ADM-13 to ADM-15, COM-08; §7.5–7.7 state machines), `../05-permissions.md`, `../04-api-spec.md`
§1–3 and § M04, `../03-database-schema.md`, `../06-ui-spec.md` §5 and §7–9, the migrations
`database/migrations/0002`–`0004` and `0008`, the reference and dev seeds, and the M02 role and
invitation endpoints (`backend/src/modules/permissions`, `backend/src/modules/accounts`).

## Decisions assumed for M04 (confirm with CIMHANS)

Development assumptions, never approvals.

| Topic | Assumed | Where |
|---|---|---|
| Logo (D1) | Official white-on-black logo only; until the files arrive, the plain text "CIMHANS Care". No substitute is drawn. | unchanged |
| Deployment, sign-in (D2, D3) | No deployment; the Firebase Auth emulator only. | unchanged |
| Durations, fees, booking flags (D5) | Stay empty until CIMHANS configures them. A service can be bookable by parents only with a duration (database rule); the admin screen cannot make an unconfigured service bookable. Fees are integer paise; `null` = not published (the clinic confirms the fee itself: APT-01's "fee confirmed by the clinic", shown to admins as "Fee not published"). Synthetic values only in test fixtures and the dev seed. | services screen, `services` |
| Guardian verification (D8) | In person at the clinic. Staff record a method (`in_person_documents`, `court_order_reviewed`, `existing_clinic_record`, `other`) and a note (required). Approve, reject (reason required) or later revoke (reason required). The four capabilities are set one by one. No images of identity documents and no government ID numbers are collected; the note field says so. Custody orders, several guardians and disputed authority are handled by clinic staff in person (open question). | guardian queue |
| Roles (D11) | The matrix in `../05-permissions.md` is unchanged: no new permission, no role gains one. Clinical director and supervisor stay therapist-account roles. | all endpoints |
| Support content (D12) | Unconfirmed; unchanged. | unchanged |
| Payments (D14) | Disabled. | unchanged |
| Clinic details (D15) | Editable in clinic settings (`settings.manage`), but `clinic.details_confirmed` and `support.details_confirmed` are not changed by any M04 screen: confirming is CIMHANS's sign-off. The PIN code stays empty until CIMHANS says which is right. Opening hours are never used as therapist availability. | clinic settings |
| Staff idle lock | 30 minutes, staff web sessions only. Staff mobile app locking is not implemented (security backlog). | unchanged |
| Legal texts | `NOT LEGAL TEXT` placeholders stay; ADR-020 stays proposed. | unchanged |
| Per-child consents | Not in M04 (no clinic texts, D9); paper consent still needs `consents.manage` (open question in `../05-permissions.md` §7). | deferred |

## Design decisions made in M04

1. **Separate statuses.** Employee profile, sign-in account, invitation, employment status,
   credential verification, clinical access and directory publication are separate records or
   fields with separate actions; none changes another. Creating an employee never grants clinical
   access or publishes a profile.
2. **Account status actions.** Staff accounts: suspend and reactivate with `employees.manage`;
   deactivate with `users.manage_security` (`POST /admin/users/{id}/deactivate`). Parent
   accounts: suspend, reactivate and deactivate with `parents.manage`. Deactivation needs step-up
   and a reason, is final, sets `tokens_valid_after` and revokes the provider's sessions; suspension
   blocks the account from the next request on (`401 account_inactive`) and is reversible. Staff
   suspension also needs step-up. Nobody changes their own account. An account holding
   `super_admin` is suspended only by an account holding `users.manage_security`, and the last
   active clinical director cannot be deactivated (`409 conflict`).
3. **Therapist profiles.** A clinical employee whose account is a therapist account (or who has
   no account yet) gets a therapist profile without clinical access when created or marked
   clinical; migration 0011 adds the missing ones for existing employees. Invitation acceptance
   (M02) did not create them.
4. **Clinical access.** Approve and revoke with `clinical_access.approve`, an active clinical
   director (`403 approval_required` otherwise) and step-up; never one's own; revocation takes
   effect on the next request; access can be approved again after a revocation.
5. **Professional profile changes (THR-12).** New table `employee_profile_changes`. A therapist
   proposes biography, years of experience, consultation languages and specialisations; one
   proposal is pending per employee (a new one replaces it, the old one becomes `withdrawn`); an
   admin with `employees.manage` approves (applies all fields together) or rejects with a note the
   therapist sees. Display name, designation, services and credentials stay administrative.
   Photos wait for the file infrastructure (M06): initials are shown.
6. **Directory.** Lists published profiles (`directory_visible`) of employees who are not
   `inactive` and whose account, if any, is not suspended or deactivated (`on_leave` stays
   listed). Filters: name, specialisation, service, language. Returned: display name,
   designation, category label, clinical or not, biography, experience, languages,
   specialisations, consultation modes, active services, verified credentials marked for the
   directory (title and issuer only). Never: employee code, work or personal contact details,
   credential numbers, addresses, internal notes, unapproved changes. "Book appointment" waits
   for M05 and is shown as not yet available.
7. **Optimistic concurrency.** Migration 0011 adds `version` to `employee_profiles`,
   `patient_profiles`, `services`, `clinic_branches` and `guardian_relationships`. Their PATCH
   endpoints need `If-Match` (`428` without, `412` on a stale version).
8. **Patient lifecycle.** Explicit actions: activate (patient number from the sequence, so
   concurrent activations never share one; a minor needs a verified guardian:
   `409 verified_guardian_required`), hold, resume (added: `on_hold` → `active`), discharge
   (refused while therapist assignments are active: `409 active_assignments`), readmit, archive.
   The patient row is locked during a change, so a second concurrent change sees the new status
   (`409 invalid_status_change`). Nothing is deleted.
9. **Linking another guardian.** Staff with `guardians.verify` add a pending link between an
   existing parent account (exact email) and a patient, then verify it like any other. Nothing is
   linked automatically from matching names, dates of birth or phone numbers. A duplicate
   prospective record (a second parent registering the same child) is archived by staff.
10. **Child registration.** One transaction creates the prospective patient and the pending link.
    A second registration by the same parent with the same first name and date of birth while the
    first is pending or verified is refused (`409 already_exists`); other families'
    registrations are never consulted. Links that are not verified show the child's name only to
    the parent who registered the child; details need a verified link (`404` otherwise).
11. **Assignments.** Only for patients who are active or on hold (as the database allows, so a
    transfer is possible during a hold), clinical active services, and therapists with an
    active therapist account, approved clinical access, not inactive, and the service among their
    active services. A start date may be today or later, never earlier; an assignment that has
    not started ends on its start date. The database refuses a second active assignment of the
    same therapist, patient and service (`409 already_exists`), and migration 0011 adds the state
    machine `active` → `ended`.
    Ending needs a reason; a transfer ends the assignment and creates the new one in one
    transaction, keeping history. Enrolled services shown to families are the services of active
    assignments; `patient_service_enrollments` stays for M05/M08.
12. **Audit viewer.** `audit.view` (super admin). Filters: actor, patient, action, category, outcome,
    date range; newest first, cursor by id. Each search writes one `audit.search` entry (filter
    names, the action or category and dates; never the viewed rows), so viewing does not recurse.
    Export: step-up, at most 5,000 rows (`422 export_too_large` otherwise), CSV with formula
    characters neutralised, audited as `audit.export`; available in the web app.
13. **Service catalogue references.** Reference seed 0003 adds the Training and Professional
    Development and Research and CSR programmes from CIMHANS's service list as non-clinical,
    non-bookable entries without durations, fees or descriptions. Existing entries are never
    overwritten.
14. **Navigation.** The shells are not rebuilt. Children's pages live under the parent's Home;
    the professional profile under the therapist's Settings; clinic settings and roles under the
    admin's Settings; the clinical director gets a "Clinical access" destination under More
    (shown only with `clinical_access.approve`).
15. **What a parent sees of a link.** `GET /parent/children` lists verified links valid today
    (with patient status and number) and the parent's own pending or rejected registrations
    (name and status only). A rejected registration shows guidance, never the clinic's reason; a
    new registration with corrected details is allowed. Revoked and expired links are not listed.
    The parent dashboard follows the same rule for pending links.
16. **Other guardians and services.** A verified guardian sees the other verified, current
    guardians of the child by name and relationship only (no contact details); a per-guardian
    restriction waits for D8. Enrolled services shown to families are the services of current
    assignments.
17. **Readmission and archive.** Readmitting a minor needs a verified, current guardian, like the
    first activation (the database checks only the first). Archiving waits until no guardian link
    is pending (`409 conflict`). Migration 0012 lets a registration that was never activated be
    archived without a patient number (the 0003 check required one).
18. **Final link decisions.** Rejected and revoked links stay as they are; the database allows one
    link per parent and patient, so re-linking the same pair after a rejection or revocation is
    not possible in M04 (a parent's corrected registration creates a new prospective record).
19. **Verification queue.** Oldest request first. Verification needs a method and a note
    (5–500 characters); flags left out keep their values; `validUntil` may not be in the past;
    one verified primary guardian per patient (`409 conflict`).
20. **Guardian contacts for therapists (THR-03).** The overview lists the verified, current
    guardians by name, relationship and primary flag; email and phone only where the link allows
    messaging (`can_message`). Supervisors and the clinical director see no more than their own
    assignments allow (supervision and break-glass come with M06).
21. **Clinical access changes** need step-up, are audited with the previous state and the number
    of active assignments, and do not end assignments: the clinic reassigns them. A therapist
    profile without an account can be approved in advance.
22. **Service catalogue (ADM-07, D5).** New services start active, in person, without duration or
    fee and not bookable. Parent booking is an explicit flag and needs an active clinical service
    with a duration; booking for prospective patients needs parent booking. Deactivating a service
    or clearing its duration needs the flags off in the same change, so reactivating never makes
    it bookable again by itself. Code and clinical status are fixed at creation; names are unique
    regardless of case. No fee is required for booking (`null` = not published; the clinic
    confirms the fee itself). A deactivated service keeps its assignments and leaves the clinic
    information parents see.
23. **Clinic settings (ADM-15, D15).** Editable: clinic name, website (https), consultation
    modes and languages; branch details; opening hours (replaced as a whole, one range per day,
    a day left out is closed); holidays for one branch or all. `clinic.details_confirmed`,
    `support.details_confirmed` and the security setting `security.staff_idle_lock_minutes` are
    not editable here. The last active branch cannot be deactivated. Holidays are added for today
    or later; past ones are kept (deleting them is refused). Settings have no version: the last
    change wins, and every change is audited with its keys.
24. **Audit viewer details (ADM-14).** Categories group actions by their domain (staff, accounts,
    access, patients, allocation, clinic, audit). Entries show the actor (staff by name, parents
    by account type and id only), action, outcome, entity, patient id, request id, IP address and
    the recorded details as key/value pairs (primitive values only; anything else is left out).
    A search is recorded after it reads, in the same transaction: it never lists itself, and no
    results are returned if the record cannot be written. Paging writes one entry per page. The
    CSV export (newest first, clinic time with offset, UTF-8 with BOM) leaves out IP addresses.
25. **Clearing a value (generated client).** The client is generated with presence records
    (`use_presence_records` in `packages/cimhans_api/swagger_parser.yaml`): an optional, nullable
    field of a request body is `({T? value})?`, where `(value: null)` sends `null` (clears the
    value) and leaving the field out keeps it. Every PATCH screen uses this.
26. **Nullable enum references (contract).** OpenAPI 3.0.3 ignores `nullable` next to a `$ref`, so
    the generator read nullable enum fields (a child's patient status before activation, the
    clinical access of non-clinical staff, an approval method, an audit category) as never null
    and failed on `null`. `buildOpenApiDocument` writes them as `oneOf: [$ref, {enum: [null]}]`
    (`nullableEnumReferences`, unit-tested on the real document); the client reads them as
    nullable.
27. **Clinical role grants** (clinical supervisor, clinical director) are made by the clinical
    director on the Clinical access page through the M02 endpoint; admins grant and revoke the
    non-clinical roles of their own account type only (employee detail, Settings → Roles and
    access).
28. **Step-up in the app.** There is no in-app re-authentication yet: an answer
    `reauthentication_required` explains why and offers to sign out, so that signing in again
    gives a recent sign-in. Nothing is changed meanwhile.
29. **Audit export** saves a file in the web app only; the Android and iOS apps say that the
    export is available on the web (no file storage of exported audit data on phones).
30. **Not editable in M04 screens:** a patient's branch, an employee's clinical status after
    creation, and credentials after they were added (verify and reject only). The API allows a
    credential correction; the screen waits until the clinic asks for it.
31. **A conflict about another employee is not a session change.** `409 employee_inactive` is
    shown as a message; only problems about the caller's own account (`account_inactive` and the
    M02 codes) make the session check itself again.
32. **Time in screens** comes from the app clock (`clockProvider`), so tests fix "today"; dates
    are clinic dates (Asia/Kolkata).
33. **Pages and sections.** Clinic pages carry their own transparent Material (as the More page
    does), so list tiles outside cards keep their ink during page transitions; section headings
    put a trailing status or action under the title when there is no room (narrow screens, large
    text). A service form reads the service again after a saved change, so the next change sends
    the new version.
34. **Data after a change.** Every change the API accepts is counted by `dataChangesProvider`
    (`lib/core/api/data_changes.dart`, through `sendChange` or `runChange`). Lists and records
    that are not the page in use (beneath the open page, or in another tab) load again when the
    count changes, and the three dashboards watch it, so going back after registering a child, a
    verification or an assignment never shows the old state. The page in use updates itself, as
    before. Changes made elsewhere (another person, another device) appear the next time the
    page loads (opened anew, or after a change made in this app): M04 has neither pull to
    refresh nor a push of changes.
35. **Screen readers.** Page and section headings are nodes of their own (`container: true`,
    heading levels 1 and 2), so a heading never merges with the only control of its section;
    tappable cards and the date field are buttons (`Semantics(button: true)`). Found in the
    browser check, where Flutter's web accessibility tree showed a section heading and its drop-down
    as one heading and a date field as a group.
36. **Checking before sending.** While a child's details are shown for checking, every field is
    read-only, the date and the choices included; "Change details" makes them editable again.

## Requirement mapping

"Exists" is what M01–M03 left; "M04" is what this milestone adds. Policies are the endpoint's
access policy; relationship checks are made in the service and answer `404`.

| Req | Story and rule | Exists | M04 (database · API · screen) | Validation, states, audit | Tests and verification | Later |
|---|---|---|---|---|---|---|
| PAR-03 | A parent registers a child as a prospective patient and sees the status. Pending shows status only. | Tables, triggers (start as prospective/pending). | `POST /parent/children` (children.register), `GET /parent/children` (children.view_own) · Home → Your children → Register a child | Names 1–80, date of birth in the past and after 1900, language en/te/hi, relationship from the closed list; duplicate refused; `child.register` | e2e allowed/refused, transaction, no cross-family leak; widget tests; browser flow `family` | — |
| PAR-04 | Child profile with authorised details only. | — | `GET /parent/children/{id}` (children.view_own + verified link) · child profile page | `404` without a verified, valid link (audited `child.read` denied) | e2e for each link status; widget; browser | Appointments M05, activities M06, reports M06 |
| PAR-07 | Care team per child, no contact details. | Dashboard care team (M03). | `GET /parent/children/{id}/care-team` · Care team screen | Verified link; active assignments only | e2e incl. after end/transfer; widget | Message button M07 |
| PAR-08 | Directory: approved profiles, filters, Book later. | `directory.view` granted. | `GET /directory/employees`, `/{id}`, `/directory/filters` · Directory list and profile | Published, not inactive, account not suspended; DTO without contacts | e2e shape and exclusions; widget; browser | Book M05, availability filter M05 |
| THR-02 | My Patients: active assignment and approved access only. | `has_active_assignment`; dashboard list. | `GET /therapist/patients` (patients.view_assigned) · Patients tab | Search, service filter, pagination; `clinicalAccess` status | e2e incl. revoked access, ended assignment | Supervisor views M06 |
| THR-03 | Patient overview. | — | `GET /therapist/patients/{id}` · overview with future sections marked | `404` audited without relationship | e2e; widget | Appointments M05; plans, activities, notes, reports M06; messages M07 |
| THR-12 | Profile edits live after admin approval. | — | `employee_profile_changes`; `GET/PATCH /therapist/profile`, `DELETE /therapist/profile/pending-change`; `GET /admin/profile-changes`, approve/reject · Settings → Professional profile; Employees → profile changes | One pending; `profile_change.submit/approve/reject/withdraw` | DB rules; e2e; widget | Photo M06 |
| ADM-02 | Patient management, no clinical content. | Lifecycle trigger, number sequence. | `GET/POST /admin/patients`, `GET/PATCH /admin/patients/{id}`, activate/hold/resume/discharge/readmit/archive · Patients tab and profile | If-Match; state machine; `patient.create/update/activate/hold/resume/discharge/readmit/archive` | DB concurrency (PG17); e2e; E8 shape test; browser | — |
| ADM-03 | Guardian verification and parent accounts. | Link table, flags, `is_verified_guardian`. | `GET /admin/guardian-links`, `/{id}`, verify/reject/revoke, `PATCH` flags, `POST /admin/patients/{id}/guardian-links`; `GET /admin/parents`, `/{id}`, suspend/reactivate/deactivate · Guardians, Parents screens | Method and note required; `guardian_link.*`, `account.suspend/reactivate/deactivate` | e2e incl. immediate revocation and per-flag checks; browser `family` | — |
| ADM-04 | Employee management. | Tables; M02 invitations. | `GET/POST /admin/employees`, `GET/PATCH /{id}`, employment, services, credentials, directory publish/unpublish, account suspend/reactivate; `POST /admin/users/{id}/deactivate` · Employees screens | If-Match; `employee.create/update/employment/services`, `credential.create/update/verify/reject`, `directory.publish/unpublish`, `account.suspend/reactivate/deactivate` | e2e; widget; browser `clinic` | Availability and leave M05 |
| ADM-05 | Allocation with history. | Table, one-active index. | `GET /admin/assignments`, `GET /admin/therapists`, `POST /admin/assignments`, end, transfer · Allocation screen | Eligibility rules; state machine; `assignment.create/end/transfer` | DB state machine; e2e; concurrency (PG17); browser | — |
| ADM-07 | Services: catalogue, durations, fees, modes, flags. | Table and rules; seeds. | `GET/POST /admin/services`, `PATCH /{id}` · Services screen | Paise integers; duration needed for parent booking; `service.create/update` | e2e; widget | Booking M05 |
| ADM-13 | View roles, grant and revoke with step-up. | M02 endpoints. | UI: Settings → Roles and access; employee detail (grant/revoke); Clinical access (clinical roles) | Existing rules | Existing e2e; widget | — |
| ADM-14 | Audit search, itself audited; export with step-up. | `audit_logs`, writer. | `GET /admin/audit-logs`, `/export` · Audit log screen | `audit.search`, `audit.export`; CSV safe | e2e; unit for CSV; browser `clinic` | — |
| ADM-15 | Clinic settings. | Settings, branches, hours, holidays tables; `GET /clinic`. | `GET/PATCH /admin/clinic-settings`, `PATCH /admin/branches/{id}`, `PUT /admin/branches/{id}/hours`, `GET/POST/DELETE /admin/holidays` · Settings → Clinic | `settings.update`, `branch.update`, `branch_hours.update`, `holiday.create/delete` | e2e; widget | Booking policy M05, templates M07 |
| COM-08 | Employee contact details never reach parents. | Comment in schema. | Directory and care-team DTOs without them | — | e2e asserts the absence of every contact field | — |

## Acceptance criteria and how they are checked

| | Criterion (`../08-milestones.md`) | Checked by |
|---|---|---|
| E1 | Parent registers a child (prospective); protected details only after verification. | e2e `children.spec.ts`; browser flow `family` |
| E2 | Verification records method and note; flags restrict access individually. | e2e `guardian-links.spec.ts`; DB checks |
| E3 | Therapist sees only patients with an active assignment and approved access; others `404`. | e2e `therapist-patients.spec.ts` |
| E4 | Directory shows approved profiles only; no employee contact details. | e2e `employees.spec.ts`, directory section (field allow-list) |
| E5 | Assignment history kept; ending removes access immediately. | e2e `assignments.spec.ts`; DB tests |
| E6 | Services, durations, fees and booking flags managed only with `services.manage`; clinic values stay unconfigured. | e2e `services.spec.ts`; seed test |
| E7 | Audit viewer search; every search audited; export needs step-up. | e2e `audit-logs.spec.ts`; browser flow `clinic` |
| E8 | Admin screens and responses never contain clinical content. | e2e `admin-isolation.spec.ts` (forbidden-key scan of every admin response) |

## Endpoint plan

All under `/api/v1`. SU = step-up (sign-in within 5 minutes). Every route declares one policy;
`contracts/access-policies.md` is regenerated.

| Method and path | Policy | Notes |
|---|---|---|
| POST /parent/children | children.register | Prospective patient + pending link |
| GET /parent/children | children.view_own | The caller's links in every status |
| GET /parent/children/{patientId} | children.view_own | Verified link |
| GET /parent/children/{patientId}/care-team | children.view_own | Verified link |
| GET /directory/employees, GET /directory/employees/{id}, GET /directory/filters | directory.view | Published profiles only |
| GET /therapist/patients, GET /therapist/patients/{patientId} | patients.view_assigned | Active assignment + approved access |
| GET /therapist/profile, PATCH /therapist/profile, DELETE /therapist/profile/pending-change | profile.manage_own | Therapist accounts only (`403` otherwise) |
| GET /therapist/clinical-access | clinical_access.approve | Active clinical director |
| POST /therapist/clinical-access/{therapistProfileId}/approve, …/revoke | clinical_access.approve, SU | Active clinical director, not self |
| GET /admin/patients, GET /admin/patients/{id} | patients.view_admin | |
| POST /admin/patients, PATCH /admin/patients/{id} | patients.manage | PATCH: If-Match |
| POST /admin/patients/{id}/activate, …/hold, …/resume, …/discharge, …/readmit, …/archive | patients.manage | |
| POST /admin/patients/{id}/guardian-links | guardians.verify | Existing parent account by email |
| GET /admin/guardian-links, GET /admin/guardian-links/{id} | guardians.verify | |
| POST /admin/guardian-links/{id}/verify, …/reject, …/revoke; PATCH /admin/guardian-links/{id} | guardians.verify | PATCH: If-Match |
| GET /admin/parents, GET /admin/parents/{userId} | parents.manage | |
| POST /admin/parents/{userId}/suspend, …/reactivate | parents.manage | |
| POST /admin/parents/{userId}/deactivate | parents.manage, SU | |
| GET /admin/employees, POST /admin/employees, GET /admin/employees/{id}, PATCH /admin/employees/{id} | employees.manage | PATCH: If-Match |
| POST /admin/employees/{id}/employment, PUT /admin/employees/{id}/services | employees.manage | |
| POST /admin/employees/{id}/credentials, PATCH …/credentials/{credentialId}, POST …/credentials/{credentialId}/verify, …/reject | employees.manage | |
| POST /admin/employees/{id}/directory/publish, …/unpublish | employees.manage | |
| POST /admin/employees/{id}/account/suspend, …/reactivate | employees.manage, SU | |
| POST /admin/users/{userId}/deactivate | users.manage_security, SU | Staff accounts |
| GET /admin/profile-changes; POST /admin/profile-changes/{id}/approve, …/reject | employees.manage | |
| GET /admin/assignments, GET /admin/therapists, POST /admin/assignments, POST /admin/assignments/{id}/end, …/transfer | assignments.manage | |
| GET /admin/services, POST /admin/services, GET /admin/services/{id}, PATCH /admin/services/{id} | services.manage | PATCH: If-Match |
| GET /admin/clinic-settings, PATCH /admin/clinic-settings | settings.manage | |
| PATCH /admin/branches/{id}, PUT /admin/branches/{id}/hours | settings.manage | PATCH: If-Match |
| GET /admin/holidays, POST /admin/holidays, DELETE /admin/holidays/{id} | settings.manage | |
| GET /admin/audit-logs | audit.view | Search audited |
| GET /admin/audit-logs/export | audit.view, SU | CSV |

## Backend steps

1. Migration `0011_clinic_management.sql`: version columns and triggers (decision 7),
   `employee_profile_changes` with its rules, the assignment state machine, the therapist profile
   backfill, an audit index by action. Database tests for every rule (allowed and refused, exact
   SQLSTATE). Reference seed 0003 (programmes) and dev seed 0004 (M04 synthetic data). Back up the
   development database before applying; `npm run db:types`.
2. Shared pieces: name-ordered cursor pagination, If-Match handling, account-status service
   (suspend, reactivate, deactivate with session revocation), relationship check for assigned
   therapists in `PatientAccessService`.
3. Employees module (admin employees, credentials, services, directory, account actions,
   profile changes), directory module, therapist profile endpoints.
4. Families: parent children, admin patients, guardian links, parents.
5. Allocation and clinical access: assignments, eligible therapists, clinical access, therapist
   patients.
6. Services and clinic settings.
7. Audit viewer and export.
8. After each module: `openapi:export`, `docs:routes`, e2e tests (positive and negative
   authorisation: `401`, `403`, wrong account type, `404` relationship), format, lint, typecheck.

## Flutter steps

1. Regenerate the client (`tool/generate_api_client.sh`). Shared helpers for lists (search,
   filters, pages), confirmation dialogs with reasons, step-up handling.
2. Parent: Your children (list, register, profile), Care team, Directory (list, filters,
   profile).
3. Therapist: Patients (list, overview), Settings → Professional profile, Clinical access
   (directors).
4. Admin: Patients (list, register, profile, lifecycle), Guardians, Parents, Employees (list,
   create, detail with credentials, services, directory, invitation, account, roles), profile
   changes, Allocation, Services, Settings → Clinic, Settings → Roles and access, Audit log, Queues.
5. ARB strings for everything; widget tests for loading, empty, error and content states;
   accessibility checks; goldens only where a screen changed on purpose.

## Verification

Backend gates (format, lint, typecheck, tests, coverage ≥ 80 % and ≥ 90 % for access-policy and
domain code, contract), PostgreSQL 17 run (portable server, as in M02.5/M03), the Auth emulator
suite, Flutter gates (format, analyze, `flutter test --concurrency=1`, web build, client check),
the browser check (the 12 existing flows plus the M04 flows, on PostgreSQL 17), the Galaxy A34
(debug APK, the M04 screens, rotation, large text, dark mode, TalkBack, background and lock),
then CI on the pushed branch. Report: `../reports/M04_CLINIC_MANAGEMENT_IMPLEMENTATION_REPORT.md`.

## Progress

Updated as steps are committed. If work stops, continue at the first step not marked done.

| Step | Status |
|---|---|
| Stage 0 · inspection, backup bundle, branch, brief | done |
| Backend 1 · migration 0011, seeds, database tests, types | done (dev database backed up and migrated) |
| Backend 2 · shared pieces | done (key cursors, If-Match/ETag, date and boolean DTO helpers, account status service, staff deactivation) |
| Backend 3 · employees, directory, therapist profile | done (`test/e2e/employees.spec.ts`; full suite green) |
| Backend 4 · children, patients, guardian links, parents | done (`children`, `patients`, `guardian-links`, `parents` e2e; migration 0012 applied to the backed-up dev database) |
| Backend 5 · assignments, clinical access, therapist patients | done (`clinical-access`, `assignments`, `therapist-patients` e2e incl. concurrent creates and transfers) |
| Backend 6 · services, clinic settings | done (`services`, `clinic-settings` e2e; contract additive only) |
| Backend 7 · audit viewer and export | done (`audit-logs` and `admin-isolation` e2e, CSV unit tests; contract additive only) |
| Flutter 1 · client, shared helpers | done (presence records; nullable enum references in the contract, decision 26) |
| Flutter 2 · parent screens | done |
| Flutter 3 · therapist screens | done |
| Flutter 4 · admin screens | done |
| Flutter 5 · strings, tests, goldens | done (widget tests in `test/features/clinic/`, accessibility in `test/accessibility/clinic_accessibility_test.dart`; 18 parent goldens regenerated for the "Your children" entry and reviewed) |
| Verification · gates, PostgreSQL 17, browser | done (backend gates and coverage on PGlite; the suite and the emulator suite on PostgreSQL 17; Flutter gates, 696 tests after the phone-run fixes; all 14 browser flows on PostgreSQL 17, again after those fixes; ten defects found and fixed, report section S) |
| Verification · Android | done on the Galaxy A34 (report section Q): five defects found and fixed (S-17 to S-21). Open: the final build on the phone (S-19 to S-21; the phone was disconnected first) and TalkBack's speech. Continue here: report section Q, "To finish" |
| Docs, report | done (`../reports/M04_CLINIC_MANAGEMENT_IMPLEMENTATION_REPORT.md`, `../operations/security-backlog.md`) |
| Push, PR, CI | done: pull request #8; CI run 51588710801 passed all 7 jobs on `f3c393c` (report section T) |
