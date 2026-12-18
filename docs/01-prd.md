# 01 · Product Requirements Document — CIMHANS Care

| | |
|---|---|
| Product | CIMHANS Care |
| Organisation | Cognizance Institute of Mental Health and Neurosciences Pvt. Ltd. (CIMHANS), Hyderabad |
| Version | 1.0 (based on the master plan + `00-plan-review.md`) |
| Status | Approved for development, pending decisions D1–D15 in `00-plan-review.md` |

Requirement IDs (e.g. `APT-03`) are referenced by milestones, milestone briefs and tests. Priority:
**Must** = required for the first production release; **Should** = planned for release 1 if time allows;
**Could** = later.

---

## 1. Summary

CIMHANS Care is a clinic management and therapy coordination platform. It connects **parents**,
**therapists** and **clinic administrators** around each patient's care: appointments, therapy
activities assigned between sessions, professional feedback, progress reports, secure messages and
clinic operations. It runs on Android, iOS and the web (including desktop browsers and tablets)
from a single Flutter codebase, backed by a NestJS API and PostgreSQL.

The first release prioritises the **Child Development Centre parent–therapist workflow**, while the
data model supports all four divisions and future branches.

## 2. Goals and non-goals

### Goals (release 1)

1. Parents can see and coordinate their children's appointments and therapy activities in one place.
2. Therapists can plan care, assign individualised activities and give feedback without paperwork.
3. Front desk and administrators can run scheduling, registrations, staff and allocations digitally.
4. Every access to patient information is authorised on the server and auditable.
5. The platform can grow to new branches, services and languages without a rebuild.

### Non-goals (release 1)

- Automated diagnosis, risk scoring or any measure presented as clinical recovery.
- Ranking, scoring or comparing children.
- Built-in video calling (links to an approved platform instead — decision D6).
- Independent accounts for adult patients or children (data model ready; feature later).
- Learning management, internship applications, workshop registration, inventory, employee
  attendance, research/CSR project management (future expansion, plan §23).
- Real online payments until a provider is approved (D14).

## 3. Users

The plan's three account types are kept. Within each, **roles** grant permissions
(full matrix: `05-permissions.md`).

| Account type | Roles | Who | Main needs |
|---|---|---|---|
| Parent | `parent` | Parents, legal guardians, authorised family caregivers | See what to do with their child this week; book and manage appointments; talk to the care team; see released progress. Often limited technical experience; mostly on Android phones; English, Telugu or Hindi speakers. |
| Therapist | `therapist`, plus optional `clinical_supervisor`, `clinical_director` | Clinical psychologists, speech-language pathologists, occupational therapists, behavioural therapists, special educators, rehabilitation psychologists, child counsellors, supervised trainees | Know today's schedule; plan care; assign and review home activities; write notes and reports; manage availability. Phones and tablets between sessions; desktop for writing. |
| Admin | `front_desk`, `clinic_admin`, `billing_officer`, `super_admin` | Reception, operations, accounts, management | Registrations and verification, scheduling, staff, allocation, services, billing, oversight. Desktop browser most of the day. |

An account's type never changes. A person who is both a parent and an employee has two accounts.

## 4. Release scope

| Milestone | Scope (summary) |
|---|---|
| M01 Foundations | Repository, documents, database schema, synthetic data, backend skeleton, CI, Flutter shell with branding |
| M02 Authentication | Registration, invitations, MFA, `/me`, role-based routing, permissions, consents, sign-out everywhere |
| M03 Dashboards | Separate parent, therapist and admin experiences, responsive navigation, support screen |
| M04 Clinic management | Patients, guardians and verification, employees, credentials, directory, allocation, services, audit log viewer |
| M05 Appointments | Availability, booking, holds, confirmations, reschedule/cancel, waiting list, series, attendance |
| M06 Therapy tasks | Plans, goals, tasks, occurrences, submissions, feedback, clinical notes, overdue job |
| M07 Communication & reports | Messaging, escalations, notifications (push/in-app/email), progress reports, announcements, privacy requests |
| M08 Billing & analytics | Invoices, payments (manual), refunds, packages, operational analytics |
| M09 Testing & security review | Full permission test matrix, accessibility, load, penetration test, upgrade review |
| M10 Production deployment | Infrastructure, monitoring, backups, store publishing |

The first production release requires M01–M07, M09 and M10. M08 can follow without blocking launch.

---

## 5. Functional requirements

### 5.1 Accounts and authentication — `AUTH`

| ID | Requirement | Priority | Milestone |
|---|---|---|---|
| AUTH-01 | Parents self-register with full name, email, mobile number and password, and accept the current privacy notice and terms (stored as consent records). | Must | M02 |
| AUTH-02 | Email must be verified before a parent can add or view a child. The mobile number is verified by OTP before booking. | Must | M02 |
| AUTH-03 | Therapist and admin accounts exist only through an admin invitation: single-use link, valid 72 hours, tied to an employee profile and an initial role. Staff cannot self-register. | Must | M02 |
| AUTH-04 | Staff must enrol multi-factor authentication (authenticator app preferred, SMS fallback) before first use. Parents may opt in. | Must | M02 |
| AUTH-05 | The first super admin and the first clinical director are created by a one-time bootstrap command run by the operator. | Must | M02 |
| AUTH-06 | After sign-in, the app calls `GET /me` and routes to the dashboard for the verified account type. There is no role switcher. | Must | M02–M03 |
| AUTH-07 | Sign out, and sign out of all devices (rejects all previously issued tokens immediately). | Must | M02 |
| AUTH-08 | Password reset through the authentication provider. | Must | M02 |
| AUTH-09 | Suspended or deactivated accounts lose access on their next request. | Must | M02 |
| AUTH-10 | Granting roles, changing permissions, exporting audit logs and deactivating staff require re-authentication within the previous 5 minutes. | Must | M02/M04 |
| AUTH-11 | Staff web sessions lock after a configurable idle period (default 30 minutes). | Should | M03 |
| AUTH-12 | Rate limits on all endpoints, stricter on authentication-related ones; App Check on mobile and web. | Must | M02 |
| AUTH-13 | Users can submit privacy requests in Settings: account deletion, data access, correction, consent withdrawal, grievance. | Must | M02 submit / M07 process |
| AUTH-14 | When a new version of a required consent document is published, users review it at next sign-in before continuing. | Must | M02 |

### 5.2 Parent portal — `PAR`

| ID | Requirement | Priority | Milestone |
|---|---|---|---|
| PAR-01 | Home dashboard for the selected child: assigned / completed / pending activity counts, next appointment, activities due today, "Book an appointment", clinic announcements. | Must | M03 layout, M06 live |
| PAR-02 | Child switcher when several children are linked. | Must | M03 |
| PAR-03 | Register a child as a *prospective* patient (name, date of birth, preferred language) and see the verification status. | Must | M04 |
| PAR-04 | Child profile: name, date of birth, patient number, other guardians (names only), assigned therapists, enrolled services, appointment history, activity history, released reports. Clinical content is shown only when the guardian link is verified and permits it. | Must | M04 |
| PAR-05 | Therapy tasks: list per child, filter by child / therapist / date / status; view instructions, due dates, frequency and approved resources; submit completion, observations, feedback and questions; read therapist feedback. | Must | M06 |
| PAR-06 | Appointments: book, view upcoming and past, cancel within policy, request a reschedule, open the online session link when available. | Must | M05 |
| PAR-07 | Care team per child with a message button where messaging is permitted. | Must | M04 / M07 |
| PAR-08 | Employee directory: search and filter by specialisation, language and availability; approved profile details; "Book appointment" for bookable clinical staff. | Must | M04 / M05 |
| PAR-09 | Progress: attendance history, activity history, parent-visible goals, released progress updates and reports. No percentages presented as clinical recovery. | Must | M07 |
| PAR-10 | Messages with the care team and clinic support. | Must | M07 |
| PAR-11 | Notification centre with read/unread state. | Must | M07 |
| PAR-12 | Bills and payments: invoices, receipts, payment history. | Should | M08 |
| PAR-13 | Settings: profile, language, notification preferences, security (MFA, sign out everywhere), privacy (consents, privacy requests), theme. | Must | M02–M07 |
| PAR-14 | Support: clinic contact and hours, urgent-help numbers, and a clear statement that the app is not monitored for emergencies. | Must | M03 |

### 5.3 Therapist portal — `THR`

| ID | Requirement | Priority | Milestone |
|---|---|---|---|
| THR-01 | Dashboard: assigned patients, today's appointments, active tasks, submissions awaiting review, patient list, today's schedule. | Must | M03 / M06 |
| THR-02 | My Patients shows only patients with an active assignment, and only after the therapist's clinical access is approved. | Must | M04 |
| THR-03 | Patient overview: profile, authorised guardian contacts, appointments, plans, tasks, notes, reports, messages. | Must | M04–M07 |
| THR-04 | Therapy plans with goals, start/review dates, status, observations and revision history. Plans by supervised therapists need supervisor approval. | Must | M06 |
| THR-05 | Create and assign tasks (§5.6). | Must | M06 |
| THR-06 | Review submissions: acknowledge, request revision, request clarification, comment. | Must | M06 |
| THR-07 | Appointments agenda (day/week); book for assigned patients; check in, start, complete, mark no-show; add an online meeting link. | Must | M05 |
| THR-08 | Progress reports: draft, approve (supervisor if required), release to guardians, withdraw. | Must | M07 |
| THR-09 | Clinical notes: draft, sign, amend; visibility *author only* or *care team*. | Must | M06 |
| THR-10 | Messages. | Must | M07 |
| THR-11 | Availability: weekly rules, leave and blocked time. | Must | M05 |
| THR-12 | Professional profile edits (bio, photo, languages, specialisations) go live after admin approval. | Should | M04 |
| THR-13 | Raise escalations; clinical director handles clinical escalations. | Must | M07 |
| THR-14 | Clinical director only: time-boxed break-glass access to an unassigned patient with a recorded reason. | Should | M06 |

### 5.4 Admin portal — `ADM`

| ID | Requirement | Priority | Milestone |
|---|---|---|---|
| ADM-01 | Dashboard: registered patients, employees, appointments (today/week), active tasks, weekly appointment chart, queues needing action. No identifiable clinical information. | Must | M03 / M08 |
| ADM-02 | Patient management: register, activate (assign patient number), edit administrative details, change status. No clinical content. | Must | M04 |
| ADM-03 | Parent management and guardian verification: verify, reject, revoke, set per-guardian permissions, deactivate. | Must | M04 |
| ADM-04 | Employee management: profiles, designation, directory category, services, credential verification, directory approval, availability, leave, invitations, suspend/reactivate. | Must | M04–M05 |
| ADM-05 | Therapist allocation: several therapists per patient (per service), transfer, end; history kept. | Must | M04 |
| ADM-06 | Appointment management: calendar by therapist/day, confirm or decline pending requests, book, reschedule, cancel, check in, no-show, waiting list, recurring series. | Must | M05 |
| ADM-07 | Service management: catalogue, durations, fees, modes, bookable flags. | Must | M04 / M05 |
| ADM-08 | Therapy task monitoring: aggregate counts only (by status, service, therapist; overdue). | Should | M06 |
| ADM-09 | Attendance register and rates. | Should | M05 |
| ADM-10 | Billing: invoices, payments, refunds, packages, summaries. | Should | M08 |
| ADM-11 | Analytics: registrations, active patients, appointments per day/week, confirmed vs cancelled, attendance, service utilisation, aggregate task completion, billing summaries. Breakdown cells with fewer than 5 people are suppressed. | Should | M08 |
| ADM-12 | Announcements: draft, publish to an audience, expire. | Should | M07 |
| ADM-13 | Permissions: view roles; grant/revoke roles (step-up authentication). | Must | M02 / M04 |
| ADM-14 | Audit log search by actor, patient, action and date; viewing the audit log is itself audited. | Must | M04 |
| ADM-15 | Clinic settings: branches, hours, holidays, booking policy, consent documents, notification templates. | Must | M04–M07 |
| ADM-16 | Privacy request and escalation queues. | Must | M07 |

### 5.5 Appointments — `APT`

| ID | Requirement | Priority | Milestone |
|---|---|---|---|
| APT-01 | Booking flow: patient → service → therapist → date and slot → in-person/online → review details and fee (or "fee confirmed by the clinic") → submit → *pending* (slot held) → confirmation → reminders. | Must | M05 |
| APT-02 | Slots are computed from the therapist's weekly availability minus leave/blocked time, clinic holidays, existing active appointments and time outside branch hours, in Asia/Kolkata. | Must | M05 |
| APT-03 | No overlapping active appointments for the same therapist or the same patient — enforced by the database. | Must | M05 |
| APT-04 | Pending holds expire automatically (default 24 h) and the requester is notified. | Must | M05 |
| APT-05 | Rescheduling creates the new appointment and marks the old one `rescheduled` in one transaction. | Must | M05 |
| APT-06 | Parents cancel within policy; the clinic cancels at any time with a reason. | Must | M05 |
| APT-07 | Waiting list per service, optionally per therapist; staff offer freed slots. | Should | M05 |
| APT-08 | Recurring appointment series (booked by staff). | Should | M05 |
| APT-09 | Reminders (default 24 h and 2 h before; configurable). | Must | M05 job, M07 delivery |
| APT-10 | Attendance is recorded by statuses: checked in, completed, no-show. | Must | M05 |
| APT-11 | Status transitions are enforced by the database (§7.1). | Must | M05 |
| APT-12 | Fees, durations and availability come only from CIMHANS configuration. A service without a configured duration cannot be booked. | Must | M05 |

### 5.6 Therapy plans and tasks — `TASK`

| ID | Requirement | Priority | Milestone |
|---|---|---|---|
| TASK-01 | Task fields: title, patient, assigned to (parent, or child through a guardian), category, therapist-authored instructions, start date, due date, frequency (once/daily/weekly/custom), priority (normal/high), approved resources, report required, review required. | Must | M06 |
| TASK-02 | Save as draft or assign immediately. | Must | M06 |
| TASK-03 | Each occurrence of a recurring task has its own record, status and submissions. | Must | M06 |
| TASK-04 | Task statuses: draft, assigned, in progress, completed, cancelled. Occurrence statuses: assigned, submitted, reviewed, needs revision, completed, overdue, cancelled. Together they cover the plan's nine statuses (§7.2). | Must | M06 |
| TASK-05 | Parents submit completion status, completion date, observations, feedback, questions and (if enabled) approved attachments. Submissions cannot be edited; a correction is a new submission. | Must | M06 |
| TASK-06 | Therapists acknowledge, request revision, request clarification, comment. Feedback cannot be edited. | Must | M06 |
| TASK-07 | A background job marks occurrences overdue; parents get one gentle reminder; late submissions are accepted. | Must | M06 |
| TASK-08 | Tasks are visible only to verified guardians of that patient; submissions only to therapists assigned to that patient (and supervisors of the author). | Must | M06 |
| TASK-09 | No ranking, scoring, streaks or comparison between children anywhere. | Must | all |
| TASK-10 | Plans have goals, review dates, status (draft, active, under review, paused, completed, archived) and a revision snapshot on every change. | Must | M06 |

### 5.7 Communication and notifications — `COM`

| ID | Requirement | Priority | Milestone |
|---|---|---|---|
| COM-01 | Conversations: parent ↔ assigned therapist (per child), parent ↔ clinic support, care team (staff only). | Must | M07 |
| COM-02 | Messages: text, timestamps, unread indicators, approved attachments, no editing; moderators may hide content (kept for audit). | Must | M07 |
| COM-03 | Every conversation shows: not for emergencies; answered during clinic hours. | Must | M07 |
| COM-04 | Escalate a message to the clinical director or clinic admin. | Must | M07 |
| COM-05 | Push and in-app notifications for: new task, task due/overdue, therapist feedback, appointment requested/confirmed/reminder/rescheduled/cancelled, report released, new message, announcements, account updates. | Must | M07 |
| COM-06 | Push text is generic; details appear only in-app after sign-in. | Must | M07 |
| COM-07 | Per-category push/email preferences (account and security notices cannot be turned off). | Should | M07 |
| COM-08 | Employees' personal phone numbers and emails are never shown to parents. | Must | M04 |

### 5.8 Billing — `BIL` (M08)

| ID | Requirement | Priority |
|---|---|---|
| BIL-01 | Invoices with line items linked to appointments, services or packages; statuses draft, issued, partially paid, paid, void, refunded. | Should |
| BIL-02 | Record payments (cash, UPI, card, bank transfer) and refunds; receipts. | Should |
| BIL-03 | Service packages (e.g. a block of sessions) with balance tracking. | Could |
| BIL-04 | Online payment through an approved gateway, disabled until approved (D14). | Could |
| BIL-05 | Invoice numbering and tax handling per the clinic's finance advice. | Should |
| BIL-06 | Never use company financial figures from public research as sample data. | Must |

---

## 6. Non-functional requirements

| Area | Requirement |
|---|---|
| Security | TLS 1.2+ everywhere; managed encryption at rest; secrets only in a secret manager; least-privilege database roles; deny-by-default API; server-side authorisation on every request; audit logging; target OWASP ASVS Level 2 at the M09 review. |
| Privacy | Data minimisation; no advertising or third-party analytics SDKs; no real patient data outside production; synthetic data in development and staging; consent recorded with document version. |
| Availability | API 99.5 % monthly (excluding announced maintenance). |
| Backups | RPO ≤ 15 minutes (point-in-time recovery), RTO ≤ 4 hours; restore drill before launch and quarterly. |
| Performance | API p95 ≤ 500 ms for reads at 50 concurrent users; mobile cold start ≤ 3 s on a mid-range Android phone; web first load ≤ 5 s on 4G. |
| Scale (launch) | 1 branch, up to ~2,000 patients and 50 staff; multi-branch ready. |
| Accessibility | WCAG 2.2 AA on web; TalkBack/VoiceOver support; text scaling to 200 % without loss of content; touch targets ≥ 48 dp; never colour alone to convey meaning. |
| Localisation | Every user-facing string externalised (ARB files) from M01; English at launch; Telugu and Hindi later; server notifications rendered from templates per language. |
| Time | Stored in UTC; scheduled and displayed in Asia/Kolkata (UTC+05:30, no daylight saving). |
| Platforms | Android and iOS (minimum versions fixed in M01-B by the Flutter/Firebase versions used); latest two versions of Chrome, Edge, Safari and Firefox; phones, tablets and desktop browsers. |
| Observability | Structured logs with request IDs; no personal or clinical data in logs; error-rate and latency alerts. |
| Maintainability | Modular code; documented; backend policy/domain code ≥ 90 % line coverage, backend overall ≥ 80 %; every endpoint has positive and negative authorisation tests. |
| Data retention | Configurable per record type; legal hold supported; deletion procedures documented (D10). |

---

## 7. Business rules and state machines

The database enforces every transition below (error `CH004`, answered as `409
invalid_status_change`); `03-database-schema.md` §5 lists the same maps as SQL. A status not
listed on the left is final. Changing a lifecycle means changing this section, a new migration and
the tests together.

### 7.1 Appointment

| From | Allowed to | Who |
|---|---|---|
| pending | confirmed, cancelled, rescheduled | Front desk/admin confirms; parent or staff cancels; hold expiry cancels (`hold_expired`) |
| confirmed | checked_in, cancelled, rescheduled, no_show | Front desk/therapist; parent may cancel/reschedule before the cut-off |
| checked_in | in_progress, cancelled | Therapist/front desk |
| in_progress | completed | Therapist |
| completed, cancelled, rescheduled, no_show | — (final) | — |

Active statuses (block the slot): pending, confirmed, checked_in, in_progress.

### 7.2 Task and occurrence

Task: `draft → assigned → in_progress → completed`, also `assigned → completed`; `cancelled` from
any non-final status. A task becomes `in_progress` at its first submission and `completed` when all
occurrences are final or the therapist completes it. Only draft tasks can be deleted.

Occurrence:

| From | To | Trigger |
|---|---|---|
| assigned | submitted | Parent submits and the task requires review |
| assigned | completed | Parent submits and no review is required |
| assigned | overdue | Due time passes without a submission (job) |
| overdue | submitted / completed | Late submission |
| submitted | reviewed | Therapist acknowledges |
| submitted | needs_revision | Therapist requests revision or clarification |
| needs_revision | submitted / completed | Parent submits again |
| any non-final | cancelled | Task cancelled |

Mapping to the plan's nine statuses: Draft, Assigned, In progress, Completed, Cancelled (task level);
Submitted, Reviewed, Needs revision, Overdue (occurrence level; Assigned, Completed and Cancelled
also exist per occurrence).

### 7.3 Therapy plan

| From | Allowed to |
|---|---|
| draft | active (needs approval), archived (discarded draft) |
| active | under_review, paused, completed |
| under_review | active, completed |
| paused | active, completed |
| completed | archived |

Approval: a therapist who is not supervised approves their own plan; a supervised therapist's plan
is approved by their supervisor or the clinical director, never by the author. Every change to a
plan or its goals writes a full revision snapshot. Completed and archived plans cannot change.

### 7.4 Progress report

`draft → approved → released → withdrawn`, and `approved → draft` to correct a report before
release (the approval is cleared and must be given again). Content changes only in `draft`; the same
approval rule as plans applies. Only a therapist assigned to the patient releases a report; that
therapist or the clinical director may withdraw it. A withdrawn report disappears from parents' views
but stays in the record and cannot be released again.

### 7.5 Guardian relationship

`pending → verified | rejected`; `verified → revoked`. Only *verified*, currently valid
relationships grant access, each limited by its own permission flags.

### 7.6 Patient

| From | Allowed to |
|---|---|
| prospective | active (patient number assigned; a minor needs ≥ 1 verified guardian), archived (enquiry closed) |
| active | on_hold, discharged |
| on_hold | active, discharged |
| discharged | active (readmission), archived |

Patients are never deleted. New patients always start as `prospective`.

### 7.7 Account

`pending_verification → active | deactivated`; `active ↔ suspended`; `active | suspended →
deactivated`. Deactivation is final (a returning person gets a new account); accounts are never
deleted.

### 7.8 Clinical note

`draft → signed` (immutable). Corrections are new notes that amend the original.

### 7.9 Other lifecycles

| Record | Transitions |
|---|---|
| Escalation | `open → acknowledged → resolved`; `open → resolved` |
| Announcement | `draft → published \| withdrawn`; `published → expired \| withdrawn` |
| Consent document | `draft → published → retired`; one published version per kind and language; published text never changes |
| Privacy request | `submitted → in_review \| rejected \| withdrawn`; `in_review → completed \| rejected \| withdrawn` |
| Resource (library) | `draft → approved \| retired`; `approved → retired`; approved by a clinical supervisor or the clinical director |
| Attachment | `pending_upload → scanning \| deleted`; `scanning → available \| rejected`; `available \| rejected → deleted` |
| Legal hold | placed, then released once |
| Break-glass session | opened by the clinical director (reason required, at most 4 hours; default 60 minutes), then ended once |

---

## 8. Content and safety rules

1. No automated diagnosis, risk score, recovery percentage or prediction.
2. No ranking, leaderboards, streaks, badges or comparisons between children.
3. Completion counts describe activities, never a child's progress or worth.
4. Messaging and the app as a whole are not emergency services; every messaging surface and the
   support screen show how to get urgent help.
5. Plain, warm, non-judgemental language; avoid clinical jargon in parent-facing text.
6. Lock-screen notifications never contain names, diagnoses, services or task content.
7. Parents see only content a clinician has released to them.

## 9. Success measures (operational, never clinical)

- Share of appointments requested through the app.
- Median time from booking request to confirmation.
- Share of assigned activities with a submission (aggregate, never per-child comparison).
- Staff time spent on scheduling phone calls (survey, before/after).
- Parent satisfaction with the app (survey).

## 10. Glossary

| Term | Meaning |
|---|---|
| Patient | The person receiving care (usually a child). |
| Guardian / parent | An adult with a verified relationship to a patient. |
| Prospective patient | A child registered by a parent but not yet verified and activated by the clinic. |
| Assignment | A therapist's active allocation to a patient (optionally for one service). |
| Task / activity | A therapist-authored home activity. |
| Occurrence | One scheduled instance of a task (e.g. Tuesday's repetition of a daily task). |
| Hold | A pending booking request that blocks its slot until confirmed or expired. |
| Break-glass | Time-boxed, audited emergency access by a clinical director. |
