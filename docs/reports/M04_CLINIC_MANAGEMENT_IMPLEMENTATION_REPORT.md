# CIMHANS Care: M04 clinic, employee, patient and family management

**Date:** 24 December 2026; the phone run, its fixes and the final check on the phone on 25
December 2026. **Branch:**
`m04-clinic-management`, built on `m03-5-android-verification` at `9247e9f` (pull request #7).
The M04 pull request is described in section T. Nothing is merged into `main`, and no earlier
pull request was merged.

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
  - the Flutter gates: 697 tests;
  - the browser check: all 14 flows on PostgreSQL 17 with the final build, the 12 earlier flows
    and the two new M04 flows;
  - the Galaxy A34 (section Q):
    - the M04 screens as a parent, a therapist and both kinds of admin;
    - landscape, larger text, dark mode, lock and unlock, background and foreground;
    - the final build, with every fix, checked on the phone. This included creating an
      employee, saving a service, and loading and retry;
  - CI: all 7 jobs on the last code commit (section T).
- **Not verified:**
  - TalkBack's speech: TalkBack's own first run took over the phone (section Q);
  - iOS (no Mac);
  - real Firebase (D3).
- **Defects:** 23 found while building and checking M04, seven of them on the phone. All are
  fixed, with tests (section S).
- **Open finding for the clinic:** without a connection to the clinic's server, the Support page
  cannot show the urgent-help numbers. This is an M03 page and was not changed: it is a clinic
  decision (D12, section V).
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

Verification was by commands whose output was read (sections N–Q). The browser check drove the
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

The phone run (section Q) repeated registration, verification, activation, allocation, the
parent's view and the audit search on the Galaxy A34, as a parent, a therapist and both kinds of
admin. It found five defects that the browser check had not (S-17 to S-21).

The final check on the phone ran the build with all five fixes. It found two more defects:
- S-22: the phone's own keyboard could not type a date;
- S-23: the allocation form, opened from a patient's record, asked the admin to choose the
  patient.

Both were fixed, and the fixed build was checked on the phone too.

**Verdict: M04 CONDITIONALLY COMPLETE — REMAINING ITEMS DOCUMENTED.**

It is not "verified, ready for M05", for these reasons:
- **TalkBack's speech was not heard.** Its own first run took over the phone. The order it reads
  was checked in the accessibility tree instead (section Q).
- **iOS has not run** (no Mac).
- **Clinic decisions are open:**
  - D5: services, durations, fees;
  - D8: the guardian verification procedure;
  - D11: staff roles;
  - D15: clinic details;
  - D12: whether the app keeps the urgent-help numbers for when it cannot reach the clinic. The
    phone showed that it cannot show them then (section V).
- **The pull request needs human review.**

No acceptance criterion failed. One browser-check run had an intermittent failure that did not
recur (section P).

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
| `f3c393c` | Documents: schema, API, permissions, UI, architecture; the security backlog |
| `6bc820a` | This report and the status documents |
| `63cb16b` | From the phone run: headings read before the text of their section (S-17), with a new accessibility rule |
| `15e5b51` | From the phone run: back links, staff wording, the allocation form and typed dates (S-18 to S-21), with tests |
| `565d7d7` | The browser check's `family` flow after those fixes |
| `2eb34ef` | The phone run in this report and the documents |
| `ab98812` | From the final check on the phone: a keyboard that can type the "/" in dates (S-22), and the allocation form's wording for one patient (S-23), with tests |
| later | The final check on the phone in this report and the documents (section T) |

## D. Traceability

Every row was verified as stated. "Browser" means the web check of section P, "phone" the
Galaxy A34 run of section Q.

| Requirement (assignment §) | Location | Verification method | Test reference | Observed result | Limitation | Status |
|---|---|---|---|---|---|---|
| 6.1 Employee records: create, edit, employment, services, credentials, account status, directory publication; nothing grants another status | `backend/src/modules/employees/`; `admin_employees.dart` | e2e, widget, browser, phone (an employee created) | `employees.spec.ts`; `admin_staff_test.dart`; flow `clinic` | Passed. A new employee is not in the directory and has no account until invited | Credentials cannot be corrected in the screen after they were added; verify and reject only (brief, decision 30) | IMPLEMENTED AND VERIFIED |
| 6.1 Creating an employee grants no clinical access | Migration 0011 (therapist profile without access); `clinical-access.service.ts` | Database, e2e | `clinic-management.spec.ts`; `clinical-access.spec.ts`; `therapist-patients.spec.ts` | Passed. Access needs the clinical director's approval | — | IMPLEMENTED AND VERIFIED |
| 6.1 Invitations reuse M02 | M02 invitation endpoints; the employee record | e2e (M02), widget, browser | `invitations.spec.ts`; `admin_staff_test.dart`; flow `clinic` | Passed. The invitation names the work email and the role | — | IMPLEMENTED AND VERIFIED |
| 6.2 Profile changes need admin approval (THR-12) | `employee_profile_changes` (0011); `/therapist/profile`; `/admin/profile-changes` | Database, e2e, widget | `clinic-management.spec.ts` (CH002, CH003, CH005); `employees.spec.ts`; `therapist_clinic_test.dart`; `admin_staff_test.dart` | Passed. One pending change at a time, and only an admin decides it | No browser flow for this workflow (workflow 4) | IMPLEMENTED AND VERIFIED (automated tests) |
| 6.3 The directory never shows contact details, internal ids, addresses, credential documents, salary, internal comments or unapproved text | Directory DTOs (allow-list) | e2e: every response key checked | `employees.spec.ts` (directory section) | Passed. Only allowed keys; no contact fields | The UUID of a directory entry is in its address: needed to open the profile | IMPLEMENTED AND VERIFIED |
| 6.4 M02 role management reused | Settings → Roles and access; the employee record; Clinical access (clinical roles) | e2e (M02), widget | `roles.spec.ts`; `admin_staff_test.dart`; `therapist_clinic_test.dart` | Passed | — | IMPLEMENTED AND VERIFIED |
| 7.1 Child registration: validation, duplicates, a check step, one transaction, no automatic link, no other family | `children.service.ts`; `parent_children.dart` | e2e, widget, browser, phone | `children.spec.ts` (concurrent registrations included); `parent_children_test.dart`; flow `family` | Passed. A duplicate (same parent, same first name and date of birth, pending or verified) is refused with `409` | Validation messages update on the next press of Continue, not while typing | IMPLEMENTED AND VERIFIED |
| 7.1 Pending and rejected guidance | `parent_children.dart` | widget, browser, phone (pending) | `parent_children_test.dart`; flow `family` | Passed. The status only; no details before verification | — | IMPLEMENTED AND VERIFIED |
| 7.2 Child profiles for no child, one child or several children | `GET /parent/children`, `/{id}`, `/care-team` | e2e, widget, browser, phone | `children.spec.ts`; `parent_children_test.dart`; flow `family` | Passed | Appointments, activities and reports come in M05 and M06 | IMPLEMENTED AND VERIFIED |
| 7.3 Admin patients: lifecycle, patient numbers safe under concurrency, no deletes, no clinical content | `patients.service.ts`; `next_patient_number()`; delete trigger (0003); 0012 | e2e on PGlite and PostgreSQL 17, database, widget, browser, phone (activation) | `patients.spec.ts` ("distinct patient numbers to concurrent activations"); `admin-isolation.spec.ts`; `admin_families_test.dart`; flow `family` | Passed | Branch not editable in the screen (decision 30) | IMPLEMENTED AND VERIFIED |
| 7.4 Guardian verification: method and a required note; approve, reject, revoke; four permissions enforced separately; revocation immediate | `guardian-links` service; `admin_guardians.dart` | e2e, widget, browser, phone (a verification and a refusal) | `guardian-links.spec.ts`; `children.spec.ts`; `admin_families_test.dart`; flow `family` | Passed. Booking turned off showed "No" on the parent's next request; after revocation the child's address answered "We couldn't find this." | Custody orders and disputed authority are handled in person (D8, open) | IMPLEMENTED AND VERIFIED |
| 7.5 Parent accounts: view, suspend, reactivate, deactivate | `parents` service; `admin_guardians.dart` | e2e, widget | `parents.spec.ts`; `admin_families_test.dart` | Passed. Deactivation needs a recent sign-in | No browser flow for suspension (flow `account` covers a deactivated account) | IMPLEMENTED AND VERIFIED |
| 8.1 Clinical access: approved and revoked by the clinical director, never by themselves | `clinical-access.service.ts`; `therapist_clinic.dart` | e2e, widget | `clinical-access.spec.ts`; `therapist_clinic_test.dart` | Passed. Approving oneself is refused; revocation removes patient access on the next request | — | IMPLEMENTED AND VERIFIED |
| 8.2 Assignments: assign, transfer, end, with history and no overlaps | `assignments.service.ts`; 0011 state machine; `admin_allocation.dart` | Database, e2e (concurrent creates and transfers, on PostgreSQL 17), widget, browser, phone (two allocations, an end) | `clinic-management.spec.ts`; `assignments.spec.ts`; `admin_staff_test.dart`; flow `family` | Passed. Two concurrent identical assignments: exactly one succeeds | — | IMPLEMENTED AND VERIFIED |
| 8.3 My Patients: an active assignment with approved access, otherwise `404` | `therapist-patients`; `has_active_assignment` | e2e, widget, browser, phone | `therapist-patients.spec.ts`; `therapist_clinic_test.dart`; flow `family` | Passed. Ended assignment and revoked access answer `404`, and the denial is audited | Supervision and break-glass come with M06 | IMPLEMENTED AND VERIFIED |
| 8.4 Patient overview with the later sections named | `therapist_clinic.dart` | widget, browser, phone | `therapist_clinic_test.dart`; flow `family` | Passed | The later sections are labels only | IMPLEMENTED AND VERIFIED |
| 8.5 Care team from real assignments, without contact details | `GET /parent/children/{id}/care-team` | e2e, widget, browser, phone | `children.spec.ts`; `parent_children_test.dart`; flow `family` | Passed. The care team was empty after the assignment ended; no `@example.com` on the parent's pages | — | IMPLEMENTED AND VERIFIED |
| 9.1 Service catalogue: `services.manage` only, integer paise, nothing invented, an unconfigured service never bookable | `service-catalogue.service.ts`; database rule (0004); `admin_clinic.dart` | e2e, widget, browser, phone (a save) | `services.spec.ts`; `admin_clinic_test.dart`; flow `clinic` | Passed. Turning booking on without a duration was refused; "No duration set · Fee not published" | Durations, fees and booking flags wait for CIMHANS (D5) | IMPLEMENTED AND VERIFIED |
| 9.2 and 9.3 Clinic settings, branches, hours, holidays; unconfirmed stays unconfirmed; no slots or booking | `clinic-settings` service; `admin_clinic.dart` | e2e, widget, browser, phone (viewed) | `clinic-settings.spec.ts`; `admin_clinic_test.dart`; flow `clinic` | Passed. No screen changes the "confirmed" settings. Opening hours are never used as availability | Booking policy (M05) | IMPLEMENTED AND VERIFIED |
| 10.1 Audit viewer: `audit.view` only; searches audited without recursion | `audit-logs.service.ts`; `admin_audit.dart` | e2e, widget, browser, phone | `audit-logs.spec.ts`; `admin_clinic_test.dart`; flow `clinic` | Passed. Each search writes one `audit.search` entry, and the viewed rows are not recorded | — | IMPLEMENTED AND VERIFIED |
| 10.2 Export: a recent sign-in, redacted, audited, safe against formula injection | `audit-logs` export; `src/core/http/csv.ts` | Unit, e2e, browser (the downloaded file parsed), phone (the web-only notice) | `csv.spec.ts`; `audit-logs.spec.ts`; flow `clinic` | Passed. 13 columns with no IP address; only the searched action; no cell starting with `= + - @`, tab or carriage return | Web only: phones say the export is available on the web (decision 29) | IMPLEMENTED AND VERIFIED |
| 10.3 M03.5 fixes kept | Section B | Tests, `netstat` | Section B | Passed | — | IMPLEMENTED AND VERIFIED |
| 10.4 Security backlog documented; no clinic security policy approved; no firewall change | `docs/operations/security-backlog.md` | Review | — | Written: S1–S11 | Every item awaits a decision | IMPLEMENTED AND VERIFIED (documentation) |
| 11 UI: design system, no gradients, no invented statistics, responsive, every state, ARB strings | `lib/features/clinic/` | widget, accessibility, golden, browser, phone | `test/features/clinic/`; `clinic_accessibility_test.dart`; goldens | Passed (sections M, Q and R) | Not run on iOS | IMPLEMENTED AND VERIFIED (web and Android) |
| 16 Android | The dev debug APK on the Galaxy A34 | Local build; the phone run and the final check | Section Q | The APK builds (exit 0). Every §16 item ran on the phone. The seven defects found there are fixed (S-17 to S-23), and the final build was checked on the phone | TalkBack's speech was not heard (an optional item) | IMPLEMENTED AND VERIFIED; TalkBack PARTIALLY VERIFIED |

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
- **From the phone run:**
  - a heading is read before the text of its section (S-17);
  - a profile, and the allocation form opened from a patient's record, open below the page they
    came from and return there (S-18, S-20);
  - a typed date is read day first (S-21), and any keyboard can type it (S-22);
  - the allocation form opened from a patient's record does not ask for the patient (S-23).
- **Storage:** nothing of M04 is kept in SharedPreferences or browser storage.

## N. Automated tests

| Check | Command | Result |
|---|---|---|
| Backend static checks | `npm run format:check`, `lint` (`--max-warnings 0`), `typecheck`, `openapi:check` | All four exit 0; "contracts/openapi.json is up to date" |
| Backend, PGlite, coverage | `VITEST_MAX_WORKERS=1 npm run test:cov` | 45 files passed, 2 skipped (the emulator suite and the PostgreSQL-only file); **489 passed**, 14 skipped (503); exit 0. Lines 95.94 % (threshold 80), `src/core/auth` 97.10 % and `src/modules` 97.00 % (thresholds 90); the M04 modules 94.64 % (employees) to 98.85 % (audit-logs). Statements 95.98 %, branches 89.26 %, functions 97.15 % |
| Backend, PostgreSQL 17 | `TEST_DATABASE_URL=… npm test` | 46 files passed, 1 skipped (the emulator suite); **494 passed**, 9 skipped (503); exit 0. `postgres-server.spec.ts` ran |
| Auth emulator suite on PostgreSQL 17 | `npm run test:backend` (in `infrastructure/local/firebase-emulator/`) | 1 file, **9 of 9 passed**, exit 0 |
| Flutter format | `dart format --output=none --set-exit-if-changed .` | 121 files, 0 changed, exit 0 |
| Flutter analyze | `flutter analyze` | No issues found |
| Flutter tests | `flutter test --concurrency=1` | **697 passed**, 0 failed, exit 0, with all the phone fixes (691 before them, 696 before S-22 and S-23). The M04 tests: `test/features/clinic/` (95), `clinic_accessibility_test.dart` (60) |
| API client | `tool/generate_api_client.sh --check` | Generated files are up to date |
| Web build | `flutter build web --dart-define-from-file=config/dev.json --no-web-resources-cdn` | Built, exit 0 |

- The phone-run fixes changed the app and the browser check only. The backend results stand.
- Nothing was lowered, disabled or skipped to pass: coverage thresholds, tests and CI jobs are
  unchanged. The phone run added a rule to the accessibility tests (S-17).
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
- **After the phone-run fixes, and again after the final check on the phone:** a new server of
  the same kind each time, for the browser check again. Each was migrated and seeded the same
  way. Each time the archive's SHA-256 was checked against the first download, and EnterpriseDB's
  signatures were valid.
- **Afterwards** each server was stopped, and its folders and generated password were deleted.
- **Docker** was not started.

## P. Browser check

`node infrastructure/local/web-check/web-check.mjs` was run against:
- the dev web build of the final app, as committed in `ab98812`, with every phone fix. The builds
  of `15e5b51` and, earlier, `320812b` had passed the same 14 flows;
- the API on PostgreSQL 17, with `WEB_CHECK_DATABASE_URL` set;
- the Auth emulator.

Each flow had a fresh browser profile and refused every other server.

| Flow | Result | Requests (app, API and emulator only) |
|---|---|---|
| parent | PASSED | 86 |
| staff | PASSED | 94 |
| security | PASSED | 71 |
| invitation | PASSED | 141 |
| consent | PASSED | 69 |
| password | PASSED | 35 |
| offline | PASSED | 66 |
| home | PASSED | 79 |
| today | PASSED | 50 |
| overview | PASSED | 78 |
| privacy | PASSED | 41 |
| account | PASSED | 32 |
| **family** (new) | PASSED | 209 |
| **clinic** (new) | PASSED | 99 (export: 1 entry, the only run on this new database) |

The last line read: "passed: parent, staff, security, invitation, consent, password, offline,
home, today, overview, privacy, family, clinic, account; passed in part: none; skipped: none;
failed: none". The exit code was 0.

The request counts vary a little from run to run. On the build of `15e5b51`, staff made 93
requests and password 39; every other count was the same.

In `family` the date of birth is typed into the date picker. It was typed with the keyboard S-22
now asks for, and came out as "15 Feb 2019" (screenshot reviewed).

One earlier run, on the build with S-17 to S-20, passed 13 flows. `today` failed once: at the
text-message enrolment the app sent no request for a code, so none came. Run alone right after,
`today` passed, and it passed again in the two final runs. The cause was not found, and it has
not happened in any other run.

Workflows 1 (registration to activation), 2 (guardian permissions and revocation), 3 (employee
onboarding), 5 (assignment and its end), 7 (services), 8 (audit search, step-up and export), 9
(admin isolation) and 10 (the 12 M03 flows) ran in the browser. Workflow 4 (directory approval
and profile change) and workflow 6 (the clinical director revoking clinical access) are covered
by e2e and widget tests only. A transfer is covered by e2e and widget tests.

## Q. Android (Galaxy A34)

**Run on 25 December 2026, in two parts.** The owner connected the phone and approved installing
the new build over the existing app, keeping its data.
- **The phone run:** the phone was disconnected before the last three fixes (S-19 to S-21) could
  be installed.
- **The final check:** the owner connected the phone again the same day. The build with all
  fixes was installed and checked. That check found S-22 and S-23, and the build with their fixes
  was installed and checked as well. That build is the final one, `ab98812`.

**Setup**
- **Phone:** Samsung Galaxy A34 5G, Android 16 (API 36), with USB debugging. Its serial number is
  not recorded anywhere.
- **Connection:** the SDK's `adb`, with `adb reverse tcp:3000 tcp:3000` and `adb reverse tcp:9099
  tcp:9099`. The phone reached the API and the Auth emulator on the computer's `127.0.0.1`.
  Nothing listened on another interface (`netstat`).
- **Build:** `flutter build apk --debug --flavor dev --dart-define-from-file=config/dev.json`,
  exit 0. It was installed with `adb install -r` four times:
  - the M04 build;
  - the build with S-17 and S-18;
  - in the final check, the build with S-17 to S-21;
  - then the final build with S-22 and S-23.

  The app's data was kept: its first-install time did not change, and the signed-in session
  survived each update. The APK was not committed.
- **Data:**
  - The API ran on the local PGlite development database. It was backed up before the phone
    run, but not again before the final check, which only added synthetic records (section V).
  - Only synthetic accounts were used.
  - The staff's second-factor codes came from the emulator; no text message was sent.
- **Method:**
  - Taps, typing and the app's accessibility tree (uiautomator) over `adb`.
  - Screenshots of the app only, kept outside the repository.
  - In the final check, keys of the phone's own keyboard were tapped where the keyboard mattered
    (S-22). Typing over `adb` bypasses the keyboard.

  Nothing else on the phone was opened or read.
- **One screenshot showed another app's notification.** It came down over the top of the screen,
  below the strip the screenshots masked. The screenshot was deleted at once, and nothing from it
  was recorded. Since then the screenshots mask the top 420 pixels. They are refused while the
  keyboard, the notification shade or a pop-up shows. Screenshots of the keyboard show only its
  keys, never its suggestion strip.

**Results**

| §16 item | Account | Done on the phone | Result | Status |
|---|---|---|---|---|
| Child registration | Sample Parent One | Register a child: Continue with the fields empty; the date of birth through the date picker; the relationship; the check step; send | The errors are read with their fields. Future dates cannot be picked. The check step is read-only. "Registration sent". A typed date was read month first (S-21, fixed afterwards). **Final check:** the date picker's input mode showed "dd/mm/yyyy". With the phone's own keyboard, the build with S-21 offered digits only and "05042021" gave "Invalid format." (S-22). With the final build, 05/04/2021 typed with the keyboard's keys became "5 Apr 2021". Sample Phone Check Child Two was then registered with a relationship note, and the clinic's page showed the same date | IMPLEMENTED AND VERIFIED |
| Parent registration | — | Not repeated. A new parent's sign-up ran on this phone in M03.5, and M04 did not change it | — | Verified in M03.5 |
| Guardian verification status | Sample Parent One | Your children after sending; the home | "Sample Phone Check Child … Waiting for verification", which does not open; the home's notice about the pending request | IMPLEMENTED AND VERIFIED |
| Child profile navigation | Sample Parent One | Sample Child One's profile: permissions, other guardians, services, care team; a care team member's profile, and back | The four permissions as Yes or No; the care team without contact details. Back went to Directory (S-18). After the fix it went to the child's profile, at the same scroll position | IMPLEMENTED AND VERIFIED |
| Employee directory, professional profile | Sample Parent One | Care team; Directory with the service filter and a name search; a profile | Psychological Assessment left only the clinical director; "speech" found the speech therapist. The profiles have no contact details. Booking and messages say they come later | IMPLEMENTED AND VERIFIED |
| Guardian verification | Sample Clinic Admin | Sign-in with the second factor; the queue; the phone's registration verified with "Documents checked in person" and a synthetic note, the permissions left at their defaults | Status Verified. The page used the parent's form labels (S-19, fixed afterwards). **Final check:** "Relationship to the child / Mother" and "About the relationship" with the parent's note. The second registration was declined with "Do not verify" and a synthetic reason: "Not verified", and the queue held only the seeded request again | IMPLEMENTED AND VERIFIED |
| Patient management | Sample Clinic Admin | Search "Phone Check"; the record (Prospective); Activate | Patient number CIM-2026-000004 | IMPLEMENTED AND VERIFIED |
| Therapist allocation | Sample Clinic Admin | From the record: Speech and Language Therapy, then Sample Speech Therapist, the summary, allocate | "Sample Speech Therapist will be assigned to Sample Phone Check Child."; back on the record with the assignment, and on the Allocation list. The More tab still held the filled-in form (S-20, fixed afterwards). **Final check:** opened from the record, the form had "Patient" as its back link and the patient without "Change". Individual Therapy and Counselling was allocated to Sample Clinical Director, and the app went back to the record ("Therapist assigned."). More, and Allocation, showed their own pages, the list with the new assignment, which was then ended with a synthetic reason ("Assignment ended."). The form's texts still asked for the patient (S-23). With the final build they read "Choose the clinical service and the therapist." and, when incomplete, "Choose the service and the therapist." | IMPLEMENTED AND VERIFIED |
| Employee management | Sample Clinic Admin | The employee list; the clinical director's record | Sections in order (after S-17). Recorded values were labelled like form fields (S-19, fixed afterwards). **Final check:** "Employee code / DEV-008" on a seeded record. Sample Phone Check Employee was created with an employee code, a work phone in the fictional range (+1 555 555 0110) and a typed joining date. Its record showed "Employee code / DEV-901", "Work phone" and "Joined on / 5 Apr 2021", with no account and no services | IMPLEMENTED AND VERIFIED |
| Service management | Sample Clinic Admin | The catalogue; the speech service's form, closed without saving | "No duration set · Fee not published"; "Offered by no employee; no active assignments"; the form showed "Offered by 1 employee; 2 active assignments". **Final check:** the description of a synthetic service from an earlier browser check was saved twice. The phone showed "Saved." and the API answered `200`. The duration and fee stayed empty, and the clinic's own services were not changed | IMPLEMENTED AND VERIFIED |
| Clinic settings | Sample Clinic Admin | Settings, then Clinic | "Not confirmed by CIMHANS", the details and the branch | IMPLEMENTED AND VERIFIED |
| My Patients | Sample Speech Therapist | The dashboard; My Patients; the new patient's overview; the professional profile | 2 assigned patients; Sample Phone Check Child listed; the care team with "(you)", the guardian and the later sections, in that order; the profile with its pending change | IMPLEMENTED AND VERIFIED |
| Audit viewer | Sample Super Admin | More, then Audit log: the filters; a search for `guardian_link.verify` | The two help texts (S-16). "Exports are available in the web app." instead of the export. The phone's verification: "Sample Clinic Admin (Administrative staff)", `from=pending; isPrimary=false; method=in_person_documents`, without the free-text note | IMPLEMENTED AND VERIFIED |
| Sign-out, role separation | All four | Sign out, and sign in as the next account | Each account saw only its own area and navigation. Sign-out returned to the welcome page | IMPLEMENTED AND VERIFIED |
| Android back | Sample Parent One, Sample Clinic Admin | Back from profiles, records and forms; in the final check from the allocation form, the guardian request and the employee record | One page up, and after S-18 to the page a profile was opened from. From Support opened by "Need urgent help?" on Home, back went to More (section V) | IMPLEMENTED AND VERIFIED |
| Keyboard | All four | Typing in the sign-in forms, the registration form, the verification note and searches; in the final check the date picker's typed date with the keyboard's own keys | Back closed the keyboard before it left a page. The typed date asked for a date keyboard, which has no "/" on this phone (S-22, fixed and checked) | IMPLEMENTED AND VERIFIED |
| Scrolling | All four | Long pages: the child profile, the patient record, the employee record | Scrolled to the end. The position was kept when coming back | IMPLEMENTED AND VERIFIED |
| Loading and retry | Sample Parent One | Final check: the phone's way to the API removed (`adb reverse --remove tcp:3000`), then Refresh on Home and "Need urgent help?". Then the way back and Try again | "We couldn't reach CIMHANS Care. Check your internet connection and try again." with Try again, and "Need urgent help?" still offered. Support then said the urgent-help numbers could not be loaded (section V). Try again loaded both pages, Home with the new child's pending notice | IMPLEMENTED AND VERIFIED |
| Landscape | Sample Clinic Admin | Rotation fixed to landscape | The side navigation rail; the pages fit | IMPLEMENTED AND VERIFIED |
| Larger text | Sample Clinic Admin | Font size 1.3, then 2.0 | The pages fit and scroll. At 2.0 a long date can wrap between the day and the month (section V) | IMPLEMENTED AND VERIFIED |
| Dark mode | All four | The phone is in dark mode; light mode for one check, then back | Both readable | IMPLEMENTED AND VERIFIED |
| TalkBack | — | Turned on over `adb` | TalkBack's own first run took over the phone: its tutorial, then a request to make and manage phone calls, declined. TalkBack was turned off again, and its speech was not heard. The order and labels it reads were checked in the accessibility tree instead, which found S-17 | PARTIALLY VERIFIED |
| Lock and unlock | Sample Parent One | The phone locked itself (secure lock screen) during the run; the owner unlocked it | The app was where it had been: Settings, signed in | IMPLEMENTED AND VERIFIED |
| Background and foreground | Sample Clinic Admin | Home, 20 seconds, then the app again | The same page at the same scroll position | IMPLEMENTED AND VERIFIED |

**Defects found on the phone:** S-17 to S-23 (section S), all fixed with tests that fail without
the fix, and each fix checked on the phone:
- S-17 and S-18 during the phone run;
- S-19 to S-21 in the final check. S-19, S-20 and S-21 had been ready only after the phone was
  disconnected (`adb devices` was empty, and Windows no longer listed the phone);
- S-22 and S-23, found in the final check, on the final build.

**Phone settings:** read at the start of the phone run and set back at its end. The final check
changed none.
- Font size 1.1, dark mode on, TalkBack and other accessibility services off, user rotation 0.
- Auto-rotate was off at the start, and on when the landscape check began: it was switched on at
  the phone, not by this run. It was left on.
- The screen timeout, stay-awake and display size were not changed.

Nothing else on the phone was changed, opened or read, apart from the one screenshot described
under Setup. CIMHANS Care Dev stays installed, signed out. The port forwards were removed at the
end.

**Still open on the phone:** TalkBack's speech. It needs someone at the phone, because TalkBack's
first run starts a tutorial and asks for a phone permission.

## R. Accessibility and responsive layout

- **Automated:** `clinic_accessibility_test.dart` checks 12 M04 pages. Each is checked at 360 dp
  and 1280 dp, in light and dark, and at 360 dp with double text size. The checks are:
  - tap target size (Android and iOS);
  - labelled tap targets;
  - text contrast;
  - since the phone run, headings read before the text of their section (S-17). This rule is in
    the M03 accessibility test (`accessibility_test.dart`) too.
- **Responsive layout:** section headings put their trailing status or action under the title
  when there is no room (S-5).
- **Found in the browser** (Flutter's web accessibility tree), where the widget tests had not
  caught them:
  - a heading merged with its section's only control (S-10);
  - the date field was a group instead of a button (S-8).

  Both are fixed. The browser flows find the controls they use by their role and label.
- **Found on the phone:**
  - In Android's accessibility tree, the one TalkBack reads: text read before its heading
    (S-17). Fixed in M02, M03 and M04 pages.
  - The phone's own keyboard could not type the "/" of a typed date (S-22). Typing a date is
    what people who cannot use the calendar grid rely on.
- **TalkBack:** partly checked (section Q). The order and labels it reads were checked in the
  accessibility tree; its speech was not heard.
- **VoiceOver:** not checked (no iPhone, no Mac).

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
| S-17 | Phone (the accessibility tree TalkBack reads) | Screen readers read a section's text before its heading: "No other verified guardians." came before "Other guardians". The same happened in M04's clinic sections, the dashboards' headers and sections (M03) and the Settings sections for the second factor and privacy (M02). Plain texts merged into the card or list item around them, and a node's own text is read before its children, the heading among them | Each section's content is a group of separate nodes in the order shown (`Semantics(explicitChildNodes: true)` in `ClinicSection`, `DashboardHeader`, `DashboardSection`, `SecondFactorSettings`, `PrivacySettingsSection`) | A new accessibility rule in both accessibility tests: a node with text of its own may not hold a heading (`test/helpers/heading_order.dart`). It failed on these pages before the fix | IMPLEMENTED AND VERIFIED, also on the phone |
| S-18 | Phone | A care team member's profile, opened from a child's profile or from Care team, had "Directory" as its back link, and Android back went to the directory | The profile opens below the page it came from (`/parent/children/<id>/team/<id>`, `/parent/more/care-team/<id>`), and its back link names that page | `parent_children_test.dart`, "a profile returns to where it was opened": the back link and Android back for each of the three origins. Without the fix two of the three fail | IMPLEMENTED AND VERIFIED, also on the phone |
| S-19 | Phone (review) | Staff pages used the labels of forms. The guardian link page said "Your relationship to the child" and "About the relationship (optional)" (the parent's form); an employee's page said "Employee code (optional)" and "Work phone (optional)" for values already recorded | "Relationship to the child", "About the relationship", "Employee code", "Work phone" | `admin_families_test.dart`, `admin_staff_test.dart` (the literal texts; they fail without the fix) | IMPLEMENTED AND VERIFIED, also on the phone |
| S-20 | Phone | After a therapist was allocated from a patient's record, the More tab still held the filled-in allocation form. The form had opened in the Allocation tab, so it stayed there when the app returned to the patient | Opened from a patient's record, the form is a page below the record (`/admin/patients/<id>/allocate`), without "Change", and returns there. Opened from Allocation, it returns to the list | `admin_staff_test.dart`: two tests, both failing without the fix | IMPLEMENTED AND VERIFIED, also on the phone |
| S-21 | Phone | A date typed into the date picker was read month first ("mm/dd/yyyy"), while every date the app shows is day first: a typed 03/04/2020 became 4 March 2020 | The date picker uses Indian English: day first, "dd/mm/yyyy" | `parent_children_test.dart`, "a typed date is read day first" (fails without the fix); flow `family` types 15/02/2019 | IMPLEMENTED AND VERIFIED, also on the phone |
| S-22 | Phone (final check) | The date picker's typed date asked for a date keyboard. The phone's own keyboard then offered digits only, without "/", and digits alone are no date the picker accepts: "05042021" gave "Invalid format." A parent could only use the calendar. Typing over `adb` had hidden this, because it bypasses the keyboard | The typed date asks for a text keyboard, which has the "/" (`keyboardType: TextInputType.text` in `pickClinicDate`) | `parent_children_test.dart`, "the typed date gets a keyboard that can type the "/"" (fails without the fix). On the phone, 05/04/2021 typed with the keyboard's own keys became 5 Apr 2021 | IMPLEMENTED AND VERIFIED, also on the phone |
| S-23 | Phone (final check, review) | Opened from a patient's record, the allocation form still said "Choose the patient, the clinical service and the therapist". When incomplete, it said "Choose the patient, the service and the therapist", though the patient is fixed there | Texts of its own there: "Choose the clinical service and the therapist. …" and "Choose the service and the therapist." | `admin_staff_test.dart`, both texts and the general form's (fails without the fix) | IMPLEMENTED AND VERIFIED, also on the phone |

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
- **The phone run's commits:** `63cb16b`, `15e5b51` and `565d7d7` were scanned the same way
  before they were pushed (`6bc820a..565d7d7`), messages included.
  - **Authors:** the repository's no-reply address.
  - **Phone serial:** checked against the serial Windows recorded for the phone, without printing
    it. Not found.
  - **Not found either:** private email addresses, local paths with the user name, keys, tokens,
    passwords, `.env` files, APKs, images, real phone numbers.
  - **Email addresses:** only `@example.com`, the no-reply address and the co-author line.
- **CI for the phone-run fixes:** run **51677711993** on `565d7d7`
  (https://github.com/prajwal816/CimhansApp/actions/runs/51677711993) passed **all 7 jobs**, the
  same jobs as above.
- **The documents of the phone run:** run **51678605199** on `2eb34ef`
  (https://github.com/prajwal816/CimhansApp/actions/runs/51678605199) passed **all 7 jobs**.
- **The final check's fix commit:** `ab98812` was scanned the same way before it was pushed
  (`2eb34ef..ab98812`), its message included.
  - **Author:** the repository's no-reply address.
  - **Phone serial:** checked against the serial Windows records for the phone, without printing
    it. Not found.
  - **Not found either:** private email addresses, local paths with the user name, keys, tokens,
    passwords, database addresses with a password, `.env` files, APKs, images, phone numbers.
  - **Email addresses:** only the no-reply address and the co-author line.
- **CI for the final check's fixes:** run **51740388312** on `ab98812`
  (https://github.com/prajwal816/CimhansApp/actions/runs/51740388312) passed **all 7 jobs**, the
  same jobs as above.
- **Later commits:** the run for these documents is shown in the pull request. This report claims
  no result for it.

## U. Decisions assumed and open questions

| Decision | Assumed for M04 (never an approval) | Needed from CIMHANS |
|---|---|---|
| D1 logo | The text "CIMHANS Care" until the official files arrive | The logo files |
| D3 sign-in | Auth emulator only | The Firebase project |
| D5 services | Durations, fees and booking flags stay empty; the programme names are placeholders | The services, durations, fees and which parents may book |
| D8 guardian verification | In person; a method and a note; no ID images or numbers; disputes in person | The procedure, custody orders, several guardians |
| D9 consents | Per-child consents deferred; paper consent needs `consents.manage` | The texts; who records paper consent |
| D11 roles | The matrix unchanged | Confirm who holds which role |
| D12 support | Unchanged, marked unconfirmed. Without a connection the Support page cannot show the numbers (section V); not changed | The urgent-help numbers and the notice; whether the app keeps the numbers, or always shows 112, for when it cannot reach the clinic |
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
- **Seen on the phone, not changed:**
  - At double text size, a long date can wrap between the day and the month. It stays readable.
  - The error under the relationship drop-down is a node of its own for screen readers, read
    after the field. The text fields read their errors with the field.
  - TalkBack's own first run (its tutorial and a request to manage phone calls) takes over the
    phone. It has nothing to do with the app, but it kept TalkBack's speech from being checked
    (section Q).
  - **Urgent help without a connection (a safety point for the clinic).** When the app cannot
    reach the clinic's server, Support says only "This app is not monitored for emergencies. The
    clinic's contact details and urgent-help numbers could not be loaded."
    - Home's "Need urgent help?" link stays, and the notice is right. But the urgent-help
      numbers (112, Tele-MANAS 14416) are clinic settings that come through the API, so they are
      not shown.
    - AGENTS.md asks the support screen to show them. This holds whenever the app is connected,
      not offline.
    - Keeping the last numbers on the device, or always showing the national emergency number
      112, would change what the app presents as urgent help. That is part of decision D12, so
      it was not changed in M04. It is an M03 page.
  - "Need urgent help?" on Home opens Support, which belongs to the More tab, so Android back from
    there goes to More, not Home. This is an M03 page and was not changed.
- **No pull to refresh and no push of changes.** Changes by someone else appear the next time a
  page loads (ADR-023).
- **No in-app re-authentication.** An action that needs a recent sign-in explains it and offers
  to sign out (decision 28).
- **Not in M04:** appointments, availability and leave (M05); plans, activities, notes, reports
  and photos (M06); messages (M07); billing (M08).
- **The browser check's records** (all synthetic) were in the temporary PostgreSQL 17 database
  and were deleted with it (section O). The local PGlite development database was backed up
  before each migration and never reset; nothing was deleted from it.
- **The phone run's records** (all synthetic) are in the local PGlite development database,
  which was backed up before the run:
  - Sample Phone Check Child, its guardian link, patient number CIM-2026-000004 and an
    assignment;
  - from the final check:
    - Sample Phone Check Child Two (prospective) with its relationship, not verified;
    - Sample Phone Check Employee (DEV-901), without an account;
    - an assignment of Sample Clinical Director to Sample Phone Check Child, ended;
    - the description of an earlier browser check's synthetic service;
    - the audit entries of all of it.

  Nothing was deleted from it.

## W. Acceptance criteria E1–E8

| # | Criterion | Verified by | Result |
|---|---|---|---|
| E1 | Parents register children as prospective patients; details only after verification | `children.spec.ts`; `parent_children_test.dart`; flow `family` | ✅ (web; phone: two registrations waiting; a verified child's details) |
| E2 | Verification records a method and a note; each flag restricts on its own | `guardian-links.spec.ts`; `children.spec.ts`; database tests; flow `family` | ✅ (web; phone: a verification with method and note, and a refusal) |
| E3 | Therapists see only assigned patients with approved access; others `404` | `therapist-patients.spec.ts`; flow `family` | ✅ (web; phone: My Patients) |
| E4 | The directory shows approved profiles only, never contact details | `employees.spec.ts` (allow-list of keys) | ✅ |
| E5 | Allocation history kept; ending removes access at once | `assignments.spec.ts`; database tests; flow `family` | ✅ (web; phone: two allocations, on the record and the list, and an end) |
| E6 | Services edited only with `services.manage`; seeded values empty | `services.spec.ts`; `seeds.spec.ts`; flow `clinic` | ✅ (web; phone: the empty values, a save that kept them empty) |
| E7 | Audit search, each search audited, export after a recent sign-in | `audit-logs.spec.ts`; `csv.spec.ts`; flow `clinic` | ✅ (web; phone: a search) |
| E8 | Admin screens and responses never contain clinical content | `admin-isolation.spec.ts` (every admin response scanned); flow `clinic` | ✅ |

"web" means the criterion was seen in the browser check; "phone" names the part also seen on the
Galaxy A34 (section Q).

## X. Release blockers (before any production use)

1. The clinic's decisions D1, D3, D5, D8, D9, D11, D12, D14 and D15, and the legal texts.
2. Professional review of privacy, clinical workflows and security (M09), and the security
   backlog decided (`docs/operations/security-backlog.md`).
3. iOS on a device; Android on more than one phone; release signing (M10).
4. A real Firebase project with its second factor and App Check (ADR-020).
5. Review and merge of pull requests #1 to #7 and the M04 pull request, in order.

## Y. Entry criteria for M05

M05 (appointments) can start from this branch once these hold:
1. **Before starting:** the M04 pull request is reviewed. The final build was checked on the
   Galaxy A34 (section Q).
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
