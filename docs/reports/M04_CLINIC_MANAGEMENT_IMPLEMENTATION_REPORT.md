# CIMHANS Care: M04 clinic, employee, patient and family management

**Date:** 24 December 2026. **Branch:** `m04-clinic-management`, built on
`m03-5-android-verification` at `9247e9f` (pull request #7). The M04 pull request is described in
section T. Nothing is merged into `main`, and no earlier pull request was merged.

**Status:** development only, **not production-ready**. All people and records are synthetic
(`Sample …` names, `@example.com` addresses, 555-01xx numbers). The clinic's details are the
development reference CIMHANS supplied, marked "Not confirmed by CIMHANS". Before any production
use, the clinic's decisions (section U) and professional review of privacy, clinical workflows
and security (M09/M10) are still required.

**In short:**
- **Built:** employees and the parent directory; child registration and child profiles; patients
  with their lifecycle; guardian verification with four separate permissions; parent accounts;
  clinical access; therapist allocation with history; My Patients; the service catalogue;
  clinic settings; the audit log viewer with a safe CSV export.
- **Verified:**
  - the backend gates on PGlite and the whole suite on PostgreSQL 17;
  - the Auth emulator suite;
  - the Flutter gates: 691 tests;
  - the browser check: all 14 flows on PostgreSQL 17, the 12 earlier flows and the two new M04
    flows;
  - CI: all 7 jobs on the last code commit (section T).
- **Not verified:**
  - the Galaxy A34: the phone was not connected during this assignment (section Q);
  - iOS (no Mac);
  - real Firebase (D3).
- **Defects:** 16 found while building and checking M04, all fixed with tests (section S).
- **Verdict (section A):** **M04 CONDITIONALLY COMPLETE — REMAINING ITEMS DOCUMENTED.**

---

## A. Executive summary

M04 gives the clinic its people and relationships in the app. Every rule is enforced by the API,
and again by the database where a rule concerns stored data. The app only reflects them.

What was built:
- **Database:** two new migrations.
  - 0011 adds version columns for edits by several people, proposed profile changes, the
    assignment lifecycle, therapist profiles for clinical staff and an audit index.
  - 0012 allows a registration that was never activated to be archived.
- **Seeds:** one reference seed (programme services; names to confirm, D5) and one synthetic
  development seed.
- **API:** 73 new routes in five new modules (`employees`, `families`, `allocation`,
  `clinic-admin`, `audit-logs`). Each route declares one access policy. No permission or role was
  added or changed.
- **App:** the parent, therapist and admin screens of `docs/06-ui-spec.md` §6.7, in
  `lib/features/clinic/`.

Verification was by commands whose output was read (sections N–P). The browser check drove the
real web build, with the real Firebase SDK against the Auth emulator and the API on PostgreSQL
17, through:
- registration;
- verification;
- activation;
- allocation;
- the parent's view;
- revocation;
- employee onboarding;
- service management;
- the audit search and export;
- admin isolation.

**Verdict: M04 CONDITIONALLY COMPLETE — REMAINING ITEMS DOCUMENTED.**

It is not "verified, ready for M05", for these reasons:
- **The phone run (§16) did not take place.** The Galaxy A34 was not connected: `adb devices`
  listed no device at any of three checks. The M04 screens have therefore not run on Android.
- **Clinic decisions are open:** D5 (services, durations, fees), D8 (the guardian verification
  procedure), D11 (staff roles) and D15 (clinic details).
- **The pull request needs human review.**

Nothing in M04 failed.

## B. M03.5 baseline

| Item | Baseline | Checked in M04 | Status |
|---|---|---|---|
| Branch and commit | `m03-5-android-verification`, `9247e9f`, pull request #7 | M04 branched from `9247e9f` | IMPLEMENTED AND VERIFIED |
| CI | Run 51414898702, 7 of 7 jobs passed | Not re-run for #7; M04's runs are in section T | — |
| Verdict | M03 CONDITIONALLY COMPLETE — REMAINING ITEMS DOCUMENTED | Unchanged; the M03 open items stay open (iOS, D12, D15) | — |
| D-1: the emulator address on a phone | `automaticHostMapping: false` | `auth_gateway_test.dart` passes in the full suite | IMPLEMENTED AND VERIFIED |
| D-2: back navigation | `PopScope` in `RoleShell` | `app_router_test.dart` passes | IMPLEMENTED AND VERIFIED |
| D-3: `android/.kotlin/` ignored | `android/.gitignore` | Unchanged | IMPLEMENTED AND VERIFIED |
| D-4: the API listens on `127.0.0.1` | `LISTEN_ADDRESS` | `env.spec.ts` passes. During the browser check the API, the Auth emulator, PostgreSQL and the web server listened on `127.0.0.1` only (`netstat`) | IMPLEMENTED AND VERIFIED |
| The 12 browser flows | Passed on PostgreSQL 17 | Passed again on PostgreSQL 17 with the M04 build (section P) | IMPLEMENTED AND VERIFIED |

## C. Repository and branch

- **Branch:** `m04-clinic-management`, created from `9247e9f`.
- **Backup:** before any change, a Git bundle of the repository was written to a backup folder
  next to the repository, outside it. It was not pushed.
- **Untouched:** the owner's uncommitted `response.md` (never staged), Docker, and the existing
  `cimhans-postgres` and `cimhans-redis` containers.
- **Development database:** never reset. It was backed up before migrations 0011 and 0012 were
  applied.
- **Commits**, each small enough to review:

| Commit | Content |
|---|---|
| `b99bd99` | The M04 brief |
| `23c361e` | Migration 0011, the programme reference seed, the synthetic M04 seed, database tests |
| `a8c8ab6` | Employees, the directory, professional profiles |
| `97270f6` | Children, patients, guardian verification, parent accounts; migration 0012 |
| `cc609de` | Clinical access, allocation, My Patients |
| `faded5d` | The service catalogue, clinic settings |
| `1a2d66c` | The audit log viewer, the export, the admin isolation check |
| `3582ec2` | Clinical roles on the clinical access list; nullable enum references in the contract |
| `7c4c225` | The regenerated API client |
| `23fc9b8` | The app's M04 screens |
| `f0bb157` | Widget, router and accessibility tests |
| `4c49cda` | Golden images: the parent home with the "Your children" entry (18 images, each reviewed) |
| `320812b` | Fixes from the browser check (section S, S-7 to S-16) with tests |
| `b10e34f` | The browser check flows `family` and `clinic` |
| `f020aaf` | The S-16 test (the two audit help texts) |
| later | Documents and this report (section T) |

## D. Traceability

Every row was verified as stated. "Browser" means the web check of section P. "Android" was not
run for any row (section Q).

| Requirement (assignment §) | Location | Verification method | Test reference | Observed result | Limitation | Status |
|---|---|---|---|---|---|---|
| 6.1 Employee records: create, edit, employment, services, credentials, account status, directory publication; nothing grants another status | `backend/src/modules/employees/`; `admin_employees.dart` | e2e, widget, browser | `employees.spec.ts`; `admin_staff_test.dart`; flow `clinic` | Passed. A new employee is not in the directory and has no account until invited | Credentials cannot be corrected in the screen after they were added; verify and reject only (brief, decision 30) | IMPLEMENTED AND VERIFIED |
| 6.1 Creating an employee grants no clinical access | Migration 0011 (therapist profile without access); `clinical-access.service.ts` | Database, e2e | `clinic-management.spec.ts`; `clinical-access.spec.ts`; `therapist-patients.spec.ts` | Passed. Access needs the clinical director's approval | — | IMPLEMENTED AND VERIFIED |
| 6.1 Invitations reuse M02 | M02 invitation endpoints; the employee record | e2e (M02), widget, browser | `invitations.spec.ts`; `admin_staff_test.dart`; flow `clinic` | Passed. The invitation names the work email and the role | — | IMPLEMENTED AND VERIFIED |
| 6.2 Profile changes need admin approval (THR-12) | `employee_profile_changes` (0011); `/therapist/profile`; `/admin/profile-changes` | Database, e2e, widget | `clinic-management.spec.ts` (CH002, CH003, CH005); `employees.spec.ts`; `therapist_clinic_test.dart`; `admin_staff_test.dart` | Passed. One pending change at a time, and only an admin decides it | No browser flow for this workflow (workflow 4) | IMPLEMENTED AND VERIFIED (automated tests) |
| 6.3 The directory never shows contact details, internal ids, addresses, credential documents, salary, internal comments or unapproved text | Directory DTOs (allow-list) | e2e: every response key checked | `employees.spec.ts` (directory section) | Passed. Only allowed keys; no contact fields | The UUID of a directory entry is in its address: needed to open the profile | IMPLEMENTED AND VERIFIED |
| 6.4 M02 role management reused | Settings → Roles and access; the employee record; Clinical access (clinical roles) | e2e (M02), widget | `roles.spec.ts`; `admin_staff_test.dart`; `therapist_clinic_test.dart` | Passed | — | IMPLEMENTED AND VERIFIED |
| 7.1 Child registration: validation, duplicates, a check step, one transaction, no automatic link, no other family | `children.service.ts`; `parent_children.dart` | e2e, widget, browser | `children.spec.ts` (concurrent registrations included); `parent_children_test.dart`; flow `family` | Passed. A duplicate (same parent, same first name and date of birth, pending or verified) is refused with `409` | Validation messages update on the next press of Continue, not while typing | IMPLEMENTED AND VERIFIED |
| 7.1 Pending and rejected guidance | `parent_children.dart` | widget, browser | `parent_children_test.dart`; flow `family` | Passed. The status only; no details before verification | — | IMPLEMENTED AND VERIFIED |
| 7.2 Child profiles for no child, one child or several children | `GET /parent/children`, `/{id}`, `/care-team` | e2e, widget, browser | `children.spec.ts`; `parent_children_test.dart`; flow `family` | Passed | Appointments, activities and reports come in M05 and M06 | IMPLEMENTED AND VERIFIED |
| 7.3 Admin patients: lifecycle, patient numbers safe under concurrency, no deletes, no clinical content | `patients.service.ts`; `next_patient_number()`; delete trigger (0003); 0012 | e2e on PGlite and PostgreSQL 17, database, widget, browser | `patients.spec.ts` ("distinct patient numbers to concurrent activations"); `admin-isolation.spec.ts`; `admin_families_test.dart`; flow `family` | Passed | Branch not editable in the screen (decision 30) | IMPLEMENTED AND VERIFIED |
| 7.4 Guardian verification: method and a required note; approve, reject, revoke; four permissions enforced separately; revocation immediate | `guardian-links` service; `admin_guardians.dart` | e2e, widget, browser | `guardian-links.spec.ts`; `children.spec.ts`; `admin_families_test.dart`; flow `family` | Passed. Booking turned off showed "No" on the parent's next request; after revocation the child's address answered "We couldn't find this." | Custody orders and disputed authority are handled in person (D8, open) | IMPLEMENTED AND VERIFIED |
| 7.5 Parent accounts: view, suspend, reactivate, deactivate | `parents` service; `admin_guardians.dart` | e2e, widget | `parents.spec.ts`; `admin_families_test.dart` | Passed. Deactivation needs a recent sign-in | No browser flow for suspension (flow `account` covers a deactivated account) | IMPLEMENTED AND VERIFIED |
| 8.1 Clinical access: approved and revoked by the clinical director, never by themselves | `clinical-access.service.ts`; `therapist_clinic.dart` | e2e, widget | `clinical-access.spec.ts`; `therapist_clinic_test.dart` | Passed. Approving oneself is refused; revocation removes patient access on the next request | — | IMPLEMENTED AND VERIFIED |
| 8.2 Assignments: assign, transfer, end, with history and no overlaps | `assignments.service.ts`; 0011 state machine; `admin_allocation.dart` | Database, e2e (concurrent creates and transfers, on PostgreSQL 17), widget, browser | `clinic-management.spec.ts`; `assignments.spec.ts`; `admin_staff_test.dart`; flow `family` | Passed. Two concurrent identical assignments: exactly one succeeds | — | IMPLEMENTED AND VERIFIED |
| 8.3 My Patients: an active assignment with approved access, otherwise `404` | `therapist-patients`; `has_active_assignment` | e2e, widget, browser | `therapist-patients.spec.ts`; `therapist_clinic_test.dart`; flow `family` | Passed. Ended assignment and revoked access answer `404`, and the denial is audited | Supervision and break-glass come with M06 | IMPLEMENTED AND VERIFIED |
| 8.4 Patient overview with the later sections named | `therapist_clinic.dart` | widget, browser | `therapist_clinic_test.dart`; flow `family` | Passed | The later sections are labels only | IMPLEMENTED AND VERIFIED |
| 8.5 Care team from real assignments, without contact details | `GET /parent/children/{id}/care-team` | e2e, widget, browser | `children.spec.ts`; `parent_children_test.dart`; flow `family` | Passed. The care team was empty after the assignment ended; no `@example.com` on the parent's pages | — | IMPLEMENTED AND VERIFIED |
| 9.1 Service catalogue: `services.manage` only, integer paise, nothing invented, an unconfigured service never bookable | `service-catalogue.service.ts`; database rule (0004); `admin_clinic.dart` | e2e, widget, browser | `services.spec.ts`; `admin_clinic_test.dart`; flow `clinic` | Passed. Turning booking on without a duration was refused; "No duration set · Fee not published" | Durations, fees and booking flags wait for CIMHANS (D5) | IMPLEMENTED AND VERIFIED |
| 9.2 and 9.3 Clinic settings, branches, hours, holidays; unconfirmed stays unconfirmed; no slots or booking | `clinic-settings` service; `admin_clinic.dart` | e2e, widget, browser | `clinic-settings.spec.ts`; `admin_clinic_test.dart`; flow `clinic` | Passed. No screen changes the "confirmed" settings. Opening hours are never used as availability | Booking policy (M05) | IMPLEMENTED AND VERIFIED |
| 10.1 Audit viewer: `audit.view` only; searches audited without recursion | `audit-logs.service.ts`; `admin_audit.dart` | e2e, widget, browser | `audit-logs.spec.ts`; `admin_clinic_test.dart`; flow `clinic` | Passed. Each search writes one `audit.search` entry, and the viewed rows are not recorded | — | IMPLEMENTED AND VERIFIED |
| 10.2 Export: a recent sign-in, redacted, audited, safe against formula injection | `audit-logs` export; `src/core/http/csv.ts` | Unit, e2e, browser (the downloaded file parsed) | `csv.spec.ts`; `audit-logs.spec.ts`; flow `clinic` | Passed. 13 columns with no IP address; only the searched action; no cell starting with `= + - @`, tab or carriage return | Web only: phones say the export is available on the web (decision 29) | IMPLEMENTED AND VERIFIED |
| 10.3 M03.5 fixes kept | Section B | Tests, `netstat` | Section B | Passed | — | IMPLEMENTED AND VERIFIED |
| 10.4 Security backlog documented; no clinic security policy approved; no firewall change | `docs/operations/security-backlog.md` | Review | — | Written: S1–S11 | Every item awaits a decision | IMPLEMENTED AND VERIFIED (documentation) |
| 11 UI: design system, no gradients, no invented statistics, responsive, every state, ARB strings | `lib/features/clinic/` | widget, accessibility, golden, browser | `test/features/clinic/`; `clinic_accessibility_test.dart`; goldens | Passed (sections M and R) | — | IMPLEMENTED AND VERIFIED (web) |
| 16 Android | The dev debug APK | Local build; the phone run not possible | — | The APK builds (exit 0); the phone was not connected | Section Q | BLOCKED (phone run); the build IMPLEMENTED AND VERIFIED |

## E. Employees

- **Administration** (`employees.manage`):
  - list, search and create employees: name, designation, category, clinical or not;
  - employee code, work contact and notes (never shown to families);
  - employment status (active, on leave, inactive) with a reason;
  - services offered;
  - credentials: added, then verified or rejected;
  - directory publication and unpublication;
  - account suspension and reactivation (recent sign-in); staff deactivation through
    `users.manage_security` (recent sign-in).
- **Separate statuses** (brief, decision 1):
  - Profile, account, invitation, employment, credential, clinical access and publication are
    separate records.
  - Changing one changes no other: an employee can be published and on leave, or have an account
    and no clinical access.
- **No clinical access by creation:**
  - Creating a clinical employee makes a therapist profile without clinical access.
  - Inviting them gives a sign-in and the invited role only.
  - Only the clinical director approves clinical access (section H).
- **Professional profile changes (THR-12):**
  - The therapist proposes a biography, years of experience, consultation languages and
    specialisations, one proposal at a time.
  - An admin approves or rejects it (a rejection needs a note). The therapist can withdraw it.
  - The database refuses changes to decided proposals and deletes (CH002), and a decision by a
    non-admin (CH005).
- **Directory (PAR-08):**
  - What is listed: published employees who are not inactive and whose account is not suspended
    or deactivated.
  - Filters: name, specialisation, service, language.
  - The response is an allow-list. It has no work or personal contact, employee code, credential
    number, address, note or unapproved change.
  - Booking waits for M05 and says so.

## F. Parent and child registration

- **Registration** (`children.register`):
  - **Fields:**
    - first name and last name, 1–80 characters;
    - date of birth: in the past, after 1900, checked against the clinic date;
    - preferred language;
    - the relationship, from a closed list.
  - **The check step:** the details are shown once more, read-only, before sending. "Change
    details" makes them editable again (S-9).
  - **One transaction** creates the prospective patient and a *pending* link. The parent's
    profile row is locked first, so two registrations at the same moment cannot both pass the
    duplicate check (tested on PostgreSQL 17).
  - **Duplicates:** the same parent with the same first name and date of birth, on a pending or
    verified link, is answered `409`. Other families' records are never searched or revealed.
- **What the parent sees:**
  - pending, rejected and revoked requests show their status and guidance only;
  - a verified link shows the child's administrative profile: patient number, status, the four
    permissions as Yes or No, the other verified guardians, the services and the care team.
- **What happens:** no link is made automatically. Every link waits for the clinic's
  verification (section G).

## G. Guardian verification

- **The verification queue** (`guardians.verify`) lists the oldest request first.
- **Verifying** needs:
  - a method: in person with documents, court order reviewed, existing clinic record, or other;
  - a note: required. The field says that no identity document images or government ID numbers
    are recorded (D8);
  - the four permissions, set one by one: booking, clinical reports, messages, billing.
- **Rejecting and revoking** need a reason.
- **Flags and revocation** apply to the next request:
  - the browser check turned booking off and saw "No" on the parent's next request;
  - after revocation, the child's page answered "We couldn't find this.";
  - e2e tests check each flag separately.
- **Staff can link another guardian:** an existing parent account, found by email, gets a pending
  link that still needs verification.
- **Parent accounts** (`parents.manage`): view, suspend, reactivate. Deactivation needs a recent
  sign-in; it signs the account out everywhere and keeps its records.

## H. Allocation and clinical access

- **Clinical access** (`clinical_access.approve`, an active clinical director, a recent sign-in):
  - approve or revoke, with the previous state and the count of active assignments in the audit
    entry;
  - a director cannot approve or revoke themselves (refused by the API; the screen shows no
    actions for one's own entry);
  - clinical roles (supervisor, director) are granted on the same page through the M02 endpoint.
- **Assignments** (`assignments.manage`):
  - **Who may be assigned:** patients who are active or on hold, and therapists with an active
    account, approved access, not inactive, and the service among their services.
  - **Lifecycle:** `active` → `ended` only (migration 0011).
  - **Ending** needs a reason.
  - **A transfer** ends one assignment and creates the next in one transaction, so the history is
    complete.
  - **Duplicates:** the database refuses a second active assignment of the same therapist,
    patient and service. Two identical requests at the same moment: exactly one succeeds (on
    PostgreSQL 17).
  - **Closing a patient:** a patient is discharged or archived only after their assignments
    ended (CH004).
- **My Patients (THR-02):**
  - Only through `has_active_assignment`: an active assignment that has started, an active
    account, approved and unrevoked access.
  - Anything else answers `404`, and the denial is audited.
  - The overview (THR-03):
    - shows the administrative details and the verified guardians;
    - shows the guardians' contact details only where the link allows messages;
    - names the sections that later milestones bring.
- **Care team (PAR-07):** from active assignments only. Names, roles and services; never contact
  details.

## I. Clinic and services

- **Service catalogue** (`services.manage`):
  - **New services** start active, in person, with no duration, no fee and not bookable.
  - **Fees** are integer paise; `null` means not published.
  - **A service is bookable by parents** only when it is clinical, active and has a duration.
    This is a database rule, and the screen cannot get around it: the browser check saw the
    refusal.
  - **Deactivating or clearing the duration** needs the booking flags off in the same change, so
    reactivating never makes a service bookable by itself.
  - **Code and clinical status** are fixed at creation.
  - **Reference seed 0003** adds the programme services with no duration or fee. Their names are
    to be confirmed (D5).
- **Clinic settings** (`settings.manage`):
  - **Editable:** the clinic name, website, consultation note, branch details, opening hours and
    holidays.
  - **Not editable:** no M04 screen changes `clinic.details_confirmed` or
    `support.details_confirmed`. Confirming is CIMHANS's sign-off, and the screen says "Not
    confirmed by CIMHANS".
  - **Not used:** opening hours are never used as therapist availability. There are no slots, no
    booking and no leave (M05).

## J. Audit

- **The viewer** (`audit.view`, the super admin):
  - **Filters:** action, category, outcome, the person who acted (an account id), the patient (a
    record id) and dates.
  - **Order:** newest first, in pages.
  - **Every search** writes one `audit.search` entry. The entry holds the filter names, the
    action or category and the dates, never the rows viewed, so viewing does not recurse.
- **The export** (`audit.view` and a recent sign-in) is a CSV of the current filters:
  - **Columns:** 13, with no IP address.
  - **Formula injection:** a cell starting with `= + - @`, a tab or a carriage return gets a
    leading apostrophe.
  - **Audit:** the export is itself audited.
  - **Where:** in the web app only. Phones say it is available on the web (decision 29).
  - **Checked in the browser:** the downloaded file was parsed. It had 3 entries of
    `service.create`, the expected header and no formula cell.
- **Admin isolation (E8):** `admin-isolation.spec.ts` scans every admin response for clinical
  keys. The browser check also showed that a therapist address leads an admin back to the admin
  area.
- **Security backlog:** recorded in `docs/operations/security-backlog.md` (S1–S11). It covers:
  - the staff app lock on phones;
  - screenshot and recent-apps protection;
  - the password manager policy;
  - the Firebase SDK logging the email address on Android;
  - release signing;
  - production sign-in;
  - Back on the second-factor step;
  - in-app step-up;
  - the export on phones;
  - rate limits;
  - the staff idle time.

  No clinic security policy was approved by this work. No firewall rule or system setting was
  changed.

## K. Database and migrations

| Migration | Content | Tests |
|---|---|---|
| 0011 `clinic_management` | `version` and `bump_version()` on five tables; `employee_profile_changes` with one pending per employee, a fixed author, admin decisions and no deletes; the assignment lifecycle; `check_patient_assignments_closed`; therapist profiles for clinical employees (no access); `audit_logs_action_idx` | `clinic-management.spec.ts`: an allowed and a refused case for each rule, with the exact SQLSTATE |
| 0012 `archive_registrations` | A prospective patient has no number; an activated one keeps it for life; a registration never activated can be archived without a number | `patients.spec.ts` |

- Both are new files. No applied migration was edited, and the runner's checksums are unchanged.
- No migration deletes or rewrites data.
- Before each was applied, the development database was backed up.
- Types were regenerated with `npm run db:types`.
- Seeds:
  - `seed/reference/0003_service_programmes.sql`: programme services without durations or fees;
  - `seed/dev/0004_synthetic_clinic_management.sql`: synthetic M04 data, for development only.

## L. Endpoints and authorisation

- **Routes:** 73 new routes, 97 in all. Each declares exactly one policy (`contracts/access-
  policies.md`, regenerated; `routes.spec.ts` fails when it is stale).
- **Recent sign-in** is required for:
  - clinical access and clinical roles;
  - staff account status;
  - staff and parent deactivation;
  - the audit export.

  The M02 roles and invitations need it already.
- **Optimistic concurrency** (ADR-021): `PATCH` of a patient, employee, service, branch or guardian
  link needs `If-Match`. Without it the answer is `428`; with a stale version, `412`.
- **Authorisation tests** for every endpoint: unauthenticated `401`, a missing permission `403`,
  the wrong account type `403`, no relationship `404` (audited).
- **The contract** (`contracts/openapi.json`) was regenerated and the client generated from it
  (ADR-022).

## M. Flutter and UI

- **Screens:** `docs/06-ui-spec.md` §6.7. They live in `lib/features/clinic/` and share their
  lists, loaders, forms and dialogs (`common.dart`).
- **Unchanged from M03:** the shells. Riverpod and go_router.
- **Design and text:** colours, type and spacing come from the design system. No gradients, no
  invented numbers. Every string is in `app_en.arb`. Dates are in Asia/Kolkata and come from the
  app clock.
- **After a change** (ADR-023): the lists beneath the open page and in other tabs load again,
  and the dashboards with them (S-7).
- **Storage:** nothing of M04 is kept in SharedPreferences or browser storage.

## N. Automated tests

| Check | Command | Result |
|---|---|---|
| Backend static checks | `npm run format:check`, `lint` (`--max-warnings 0`), `typecheck`, `openapi:check` | All four exit 0; "contracts/openapi.json is up to date" |
| Backend, PGlite, coverage | `VITEST_MAX_WORKERS=1 npm run test:cov` | 45 files passed, 2 skipped (the emulator suite and the PostgreSQL-only file); **489 passed**, 14 skipped (503); exit 0. Lines 95.94 % (threshold 80), `src/core/auth` 97.10 % and `src/modules` 97.00 % (thresholds 90); the M04 modules 94.64 % (employees) to 98.85 % (audit-logs). Statements 95.98 %, branches 89.26 %, functions 97.15 % |
| Backend, PostgreSQL 17 | `TEST_DATABASE_URL=… npm test` | 46 files passed, 1 skipped (the emulator suite); **494 passed**, 9 skipped (503); exit 0. `postgres-server.spec.ts` ran |
| Auth emulator suite on PostgreSQL 17 | `npm run test:backend` (in `infrastructure/local/firebase-emulator/`) | 1 file, **9 of 9 passed**, exit 0 |
| Flutter format | `dart format --output=none --set-exit-if-changed .` | 120 files, 0 changed, exit 0 |
| Flutter analyze | `flutter analyze` | No issues found |
| Flutter tests | `flutter test --concurrency=1` | **691 passed**, 0 failed, exit 0. The M04 tests: `test/features/clinic/` (89), `clinic_accessibility_test.dart` (60) |
| API client | `tool/generate_api_client.sh --check` | Generated files are up to date |
| Web build | `flutter build web --dart-define-from-file=config/dev.json --no-web-resources-cdn` | Built, exit 0 |

- Nothing was lowered, disabled or skipped to pass: coverage thresholds, tests and CI jobs are
  unchanged.
- Golden images changed only on purpose: the 18 parent home and shell images that show the "Your
  children" entry, each reviewed.

## O. PostgreSQL 17

- **The server:** a portable PostgreSQL 17.12 in the session's temporary folder, on
  `127.0.0.1:55432`, with a generated password that was never printed.
- **What ran on it:**
  - the whole backend suite;
  - the emulator suite;
  - a development database on it, migrated (12 migrations) and seeded (3 reference seeds, 4 dev
    seeds), with the API serving the browser check from it.
- **Afterwards** the server was stopped, and its folders and generated password were deleted.
- **Docker** was not started.

## P. Browser check

`node infrastructure/local/web-check/web-check.mjs` was run against:
- the dev web build of the app as committed in `320812b`;
- the API on PostgreSQL 17, with `WEB_CHECK_DATABASE_URL` set;
- the Auth emulator.

Each flow had a fresh browser profile and refused every other server.

| Flow | Result | Requests (app, API and emulator only) |
|---|---|---|
| parent | PASSED | 86 |
| staff | PASSED | 93 |
| security | PASSED | 71 |
| invitation | PASSED | 141 |
| consent | PASSED | 69 |
| password | PASSED | 39 |
| offline | PASSED | 66 |
| home | PASSED | 79 |
| today | PASSED | 50 |
| overview | PASSED | 78 |
| privacy | PASSED | 41 |
| account | PASSED | 32 |
| **family** (new) | PASSED | 215 |
| **clinic** (new) | PASSED | 99 (export: 3 entries) |

The last line read: "passed: parent, staff, security, invitation, consent, password, offline,
home, today, overview, privacy, family, clinic, account; passed in part: none; skipped: none;
failed: none". The exit code was 0.

Workflows 1 (registration to activation), 2 (guardian permissions and revocation), 3 (employee
onboarding), 5 (assignment and its end), 7 (services), 8 (audit search, step-up and export), 9
(admin isolation) and 10 (the 12 M03 flows) ran in the browser. Workflow 4 (directory approval
and profile change) and workflow 6 (the clinical director revoking clinical access) are covered
by e2e and widget tests only. A transfer is covered by e2e and widget tests.

## Q. Android (Galaxy A34)

**BLOCKED: the phone was not connected.** `adb devices` listed no device at three checks during
this assignment. Nothing was installed, and nothing on the phone was touched.

Not done on a phone:
- the M04 screens;
- landscape;
- larger text;
- dark mode;
- TalkBack;
- lock and unlock;
- background and foreground.

What exists instead:
- the dev debug APK of the M04 app builds locally:
  `flutter build apk --debug --flavor dev --dart-define-from-file=config/dev.json` exited 0. The
  APK stays in the ignored `build/` folder and was not committed;
- CI builds the three Android flavors (section T);
- the widget, golden and accessibility tests cover 360 dp phones, double text size and dark
  mode;
- the M03.5 phone run (sign-in, dashboards, support) still applies to the unchanged parts.

To run it, follow `docs/operations/android-device-testing.md`:
1. Connect the phone with USB debugging allowed.
2. `adb reverse tcp:3000 tcp:3000` and `adb reverse tcp:9099 tcp:9099`.
3. `flutter build apk --debug --flavor dev --dart-define-from-file=config/dev.json`.
4. `adb install -r` with the built APK, which keeps the app's data.
5. Sign in as the synthetic accounts.

## R. Accessibility and responsive layout

- **Automated:** `clinic_accessibility_test.dart` checks 12 M04 pages. Each is checked at 360 dp
  and 1280 dp, in light and dark, and at 360 dp with double text size. The checks are tap target
  size (Android and iOS), labelled tap targets, and text contrast.
- **Responsive layout:** section headings put their trailing status or action under the title
  when there is no room (S-5).
- **Found in the browser** (Flutter's web accessibility tree), where the widget tests had not
  caught them:
  - a heading merged with its section's only control (S-10);
  - the date field was a group instead of a button (S-8).

  Both are fixed. The browser flows find the controls they use by their role and label.
- **Not checked:** TalkBack and VoiceOver on devices (section Q).

## S. Defects found and fixed

| ID | Found by | Defect | Fix | Test | Status |
|---|---|---|---|---|---|
| S-1 | Building the app on the generated client | Nullable enum values (a child's status before activation, clinical access of non-clinical staff) failed in the generated client: OpenAPI 3.0.3 ignores `nullable` beside `$ref` | The contract writes `oneOf: [$ref, {enum: [null]}]` (decision 26) | Unit test on the real document; client tests | IMPLEMENTED AND VERIFIED |
| S-2 | Building the app | `409 employee_inactive` (about another employee) made the session check itself again | Only problems about the caller's own account do (decision 31) | `session_controller_test.dart` | IMPLEMENTED AND VERIFIED |
| S-3 | Building the app | Screens used the device's clock, not the app clock | `clockProvider` (decision 32) | Tests with a fixed "today" | IMPLEMENTED AND VERIFIED |
| S-4 | Debug build | List tiles lost their ink during page transitions (a framework error in debug builds) | Clinic pages carry their own transparent Material | Widget tests | IMPLEMENTED AND VERIFIED |
| S-5 | Layout tests | A section heading overflowed at 360 dp with large text | The trailing status or action wraps under the title | Accessibility tests, text × 2 | IMPLEMENTED AND VERIFIED |
| S-6 | Building the app | The service form stayed busy and kept the old version after a saved change | The form reads the service again | `admin_clinic_test.dart` | IMPLEMENTED AND VERIFIED |
| S-7 | Browser | Lists beneath the open page or in another tab kept old data after a change (after a registration, "Back to your children" showed no child) | `dataChangesProvider` (ADR-023) | `parent_children_test.dart`, `admin_families_test.dart` | IMPLEMENTED AND VERIFIED |
| S-8 | Browser | The date field and tappable cards were not buttons for screen readers | `Semantics(button: true)` | `parent_children_test.dart` | IMPLEMENTED AND VERIFIED |
| S-9 | Browser | The date and choices stayed editable on the check step | Read-only until "Change details" | `parent_children_test.dart` | IMPLEMENTED AND VERIFIED |
| S-10 | Browser | A heading merged with its section's only control: the service drop-down was announced as "heading Service Service" | Headings are nodes of their own (`container: true`, levels 1 and 2) | `admin_staff_test.dart` (fails without the fix) | IMPLEMENTED AND VERIFIED |
| S-11 | Browser | Allocation from a patient's record said "the chosen patient" | The summary names the patient | `admin_staff_test.dart` | IMPLEMENTED AND VERIFIED |
| S-12 | Browser (review) | An unpublished fee read "Fee confirmed by the clinic", which sounds as if a fee had been confirmed | "Fee not published" | `admin_clinic_test.dart` (the literal text) | IMPLEMENTED AND VERIFIED |
| S-13 | Browser (review) | "(Clinic staff (admin))" in an audit entry | "Administrative staff" | Flow `clinic` | IMPLEMENTED AND VERIFIED |
| S-14 | Review | The admin's employee forms said "About you" | "Biography" | `admin_staff_test.dart` | IMPLEMENTED AND VERIFIED |
| S-15 | Browser (review) | "Offered by 0; 0 active assignments" | Plurals: "Offered by no employee; no active assignments" | `admin_clinic_test.dart`; flow `clinic` | IMPLEMENTED AND VERIFIED |
| S-16 | Browser (review) | One help text sent both audit id filters to "the patient or employee page", but the person filter needs an account id, which is not the employee page's id | Separate help texts | `admin_clinic_test.dart` (the literal texts); flow `clinic` (screenshot reviewed) | IMPLEMENTED AND VERIFIED; see V |

No defect from M03 or M03.5 reappeared.

## T. Pull request and CI

- **Branch:** `m04-clinic-management`, pushed by name, with no force push and no other refs.
- **Pull request:** **#8** (https://github.com/prajwal816/CimhansApp/pull/8), base
  `m03-5-android-verification`. It is not merged and not set to merge automatically.
- **Merge order:** #1 → #2 → … → #7 → #8, each after human review.
- **Scan before pushing:** all 16 outgoing commits (`9247e9f..f3c393c`), their messages included,
  were scanned.
  - **Authors:** every commit uses the repository's no-reply address.
  - **Not found:**
    - private email addresses;
    - local paths with the user name;
    - device serial numbers;
    - keys, tokens or passwords;
    - `.env` files;
    - database backups;
    - APKs;
    - screenshots.
  - **Images:** the only ones are the 18 golden test images.
  - **Phone numbers:** only the fictional 555-01xx range, and an all-zero number in a test.
  - **Email addresses:** only `@example.com`.
- **CI:** run **51588710801** on `f3c393c`, the last code commit
  (https://github.com/prajwal816/CimhansApp/actions/runs/51588710801), passed **all 7 jobs**:
  - Flutter: l10n, the API client check, format, analyze, tests and the web builds;
  - Flutter: the Android builds of the dev, staging and prod flavors;
  - Flutter: the iOS build, without code signing;
  - Backend: format, lint, types, build, contract and tests on PGlite;
  - Backend: the tests on PostgreSQL 17;
  - Backend: real ID tokens from the Firebase Auth emulator, on PostgreSQL 17;
  - PostgreSQL 17: what the server log keeps (synthetic values).
- **Later commits:** the run for this report and the status documents is shown in the pull
  request. This report claims no result for it.

## U. Decisions assumed and open questions

| Decision | Assumed for M04 (never an approval) | Needed from CIMHANS |
|---|---|---|
| D1 logo | The text "CIMHANS Care" until the official files arrive | The logo files |
| D3 sign-in | Auth emulator only | The Firebase project |
| D5 services | Durations, fees and booking flags stay empty; the programme names are placeholders | The services, durations, fees and which parents may book |
| D8 guardian verification | In person; a method and a note; no ID images or numbers; disputes in person | The procedure, custody orders, several guardians |
| D9 consents | Per-child consents deferred; paper consent needs `consents.manage` | The texts; who records paper consent |
| D11 roles | The matrix unchanged | Confirm who holds which role |
| D12 support | Unchanged, marked unconfirmed | The urgent-help numbers and the notice |
| D14 payments | Disabled | A provider |
| D15 clinic details | Editable; never marked confirmed by a screen; the PIN code empty | Confirm the address, PIN code and hours |
| Staff idle time | 30 minutes, staff web only | The value; an app lock on phones (security backlog S1) |
| Legal texts | NOT LEGAL TEXT placeholders | The texts |

## V. Placeholders and limits

- **Clinic data:**
  - programme services and every duration, fee and booking flag are placeholders or empty (D5);
  - the clinic details are unconfirmed (D15);
  - the legal texts are NOT LEGAL TEXT.
- **Audit filters:**
  - The filters by person and by patient need complete ids. The app shows a patient's record id
    and an actor's account id in audit entries and in the export, but not on the employee page.
  - Searching by person is therefore easiest with an id taken from an earlier entry.
  - A "show this person's entries" action is a later improvement.
- **Validation messages** update on the next press of Continue or Save, not while typing.
- **No pull to refresh and no push of changes.** Changes by someone else appear the next time a
  page loads (ADR-023).
- **No in-app re-authentication.** An action that needs a recent sign-in explains it and offers
  to sign out (decision 28).
- **Not in M04:** appointments, availability and leave (M05); plans, activities, notes, reports
  and photos (M06); messages (M07); billing (M08).
- **The browser check's records** (all synthetic) were in the temporary PostgreSQL 17 database
  and were deleted with it (section O). The local PGlite development database was backed up
  before each migration and never reset; nothing was deleted from it.

## W. Acceptance criteria E1–E8

| # | Criterion | Verified by | Result |
|---|---|---|---|
| E1 | Parents register children as prospective patients; details only after verification | `children.spec.ts`; `parent_children_test.dart`; flow `family` | ✅ (web) |
| E2 | Verification records a method and a note; each flag restricts on its own | `guardian-links.spec.ts`; `children.spec.ts`; database tests; flow `family` | ✅ (web) |
| E3 | Therapists see only assigned patients with approved access; others `404` | `therapist-patients.spec.ts`; flow `family` | ✅ (web) |
| E4 | The directory shows approved profiles only, never contact details | `employees.spec.ts` (allow-list of keys) | ✅ |
| E5 | Allocation history kept; ending removes access at once | `assignments.spec.ts`; database tests; flow `family` | ✅ (web) |
| E6 | Services edited only with `services.manage`; seeded values empty | `services.spec.ts`; `seeds.spec.ts`; flow `clinic` | ✅ (web) |
| E7 | Audit search, each search audited, export after a recent sign-in | `audit-logs.spec.ts`; `csv.spec.ts`; flow `clinic` | ✅ (web) |
| E8 | Admin screens and responses never contain clinical content | `admin-isolation.spec.ts` (every admin response scanned); flow `clinic` | ✅ |

"(web)" means that the criterion was seen in the browser but not on a phone (section Q).

## X. Release blockers (before any production use)

1. The clinic's decisions D1, D3, D5, D8, D9, D11, D12, D14 and D15, and the legal texts.
2. Professional review of privacy, clinical workflows and security (M09), and the security
   backlog decided (`docs/operations/security-backlog.md`).
3. iOS on a device; Android on more than one phone; release signing (M10).
4. A real Firebase project with its second factor and App Check (ADR-020).
5. Review and merge of pull requests #1 to #7 and the M04 pull request, in order.

## Y. Entry criteria for M05

M05 (appointments) can start from this branch once these hold:
1. **Before starting:**
   - the M04 pull request is reviewed;
   - the Galaxy A34 run of section Q is done, or the owner accepts it as open.
2. **D4 and D6 decide the rules:**
   - D4: booking and the cancellation policy;
   - D6: availability and leave.

   Without them, M05 builds with the documented defaults and leaves policy values empty.
3. **D5 decides what can be booked:** without durations no service can be booked, as the
   database rule requires. M05 therefore needs at least synthetic durations in development,
   never in production.
4. **The M04 pieces M05 needs exist and are tested:**
   - assignments;
   - the service catalogue with its booking rule;
   - clinic hours and holidays;
   - the guardians' `can_book` flag.
