# 00 · Plan review — gaps, problems and decisions

| | |
|---|---|
| Reviewed document | *CIMHANS Care — Master Application Development Plan* (sections 1–24) |
| Review date | 18 December 2026 |
| Outcome | Plan accepted as the basis for development, with the changes below. Every later document in `docs/` already applies them. |

This is step 1–2 of section 24 of the plan ("review the plan; identify missing requirements or
architectural problems"). Items marked **Decision** need an answer from CIMHANS; until then the
documents use the stated default so work is not blocked.

---

## 1. Verdict

The plan is a sound foundation: it is staged, security-first, uses synthetic data, forbids automated
diagnoses and child rankings, and puts authorisation on the server. Its main weaknesses are:

1. The client structure would triplicate Flutter code and implies microservices a small clinic does not need.
2. Three roles are too coarse for real clinic operations (front desk, billing, clinical supervision, trainees).
3. Several workflows that make or break the product are unspecified: how a new family becomes a verified
   patient, how booking requests hold slots, recurring sessions, clinical-note sign-off, safeguarding
   escalation, account deletion vs. record retention, consent versioning.
4. Infrastructure choices are missing: hosting region, background jobs, database access layer, email,
   video consultations, error monitoring.

None of these require changing the plan's goals — only making them precise.

---

## 2. Technology stack evaluation

| Component | Plan | Verdict | Notes |
|---|---|---|---|
| Client (Android, iOS, web, desktop browsers, tablets) | Flutter + Dart | **Keep** | One codebase, all targets. Desktop = Flutter web in a desktop browser; no native desktop builds needed. Flutter web's first load is heavy (a few MB) — acceptable for a signed-in portal, not for a public marketing site (cimhans.com already exists). |
| Backend | NestJS + TypeScript | **Keep** | Modules map to domains; guards fit role/permission checks; `@nestjs/swagger` generates the OpenAPI contract used to generate the Dart client. **Pinned to NestJS 11 + TypeScript 5.9 (CommonJS).** NestJS 12 is ESM-only and TypeScript 7 is the new native compiler; upgrading is a planned, separately-tested task (M09), not a launch blocker. |
| Database | PostgreSQL | **Keep** | Managed PostgreSQL 17 in an India region. Exclusion constraints make double-booking impossible at the database level; point-in-time recovery covers backups. |
| Database access | *not specified* | **Add: SQL-first migrations + Kysely** | Plain `.sql` migration files are the source of truth, so constraints, triggers and partial indexes are visible and reviewable. Kysely gives type-safe queries without an ORM that might silently drop database features it cannot model. |
| Authentication | "Managed authentication service" | **Specify: Firebase Authentication, upgraded to Google Cloud Identity Platform** | Same Firebase project as push notifications; email/password, phone OTP, MFA (TOTP/SMS), App Check against SMS abuse, local emulator for development. **Roles and permissions stay in PostgreSQL**, never in token claims, so deactivation and role changes take effect immediately. Firebase Authentication isn't a regional service, so sign-in identities (name, email, phone — never clinical data) may be stored outside India — include this in the privacy review. |
| API | REST | **Keep** | `/api/v1`, OpenAPI 3, errors as RFC 9457 `application/problem+json`, idempotency keys for bookings and submissions. |
| Push notifications | Firebase Cloud Messaging | **Keep** | Push text is always generic ("You have a new update"); details load in-app after sign-in. |
| File storage | Protected cloud object storage | **Specify: Google Cloud Storage, private bucket, India region** | Uniform bucket-level access, no public objects, V4 signed URLs valid ≤ 5 minutes, issued only after an authorisation check; uploads quarantined until scanned. |
| Background jobs | *missing* | **Add: pg-boss (jobs stored in PostgreSQL)** | Reminders, overdue tasks, expiry of unconfirmed booking holds, notification fan-out. No Redis to run. |
| Hosting | *missing* | **Recommend: Google Cloud, `asia-south1` (Mumbai)** | Cloud Run (API + worker), Cloud SQL for PostgreSQL (HA + PITR), Cloud Storage, Secret Manager, Cloud Logging; Firebase Hosting for the Flutter web build. Keeps data in India and everything with one vendor alongside Firebase. **Decision D2.** |
| Email | *missing* | **Add a transactional email provider** | For appointment confirmations and invitations (Firebase sends its own auth emails). Provider chosen in M07. |
| Video consultations | *missing* | **Decision D6** | Default for v1: clinic staff attach a meeting link (e.g. Google Meet) to an online appointment; the app shows it only to authorised participants near the session time. Building video into the app is out of scope for v1. |
| Error monitoring | *missing* | **Add** | Cloud Logging / Error Reporting with personal-data scrubbing; no clinical content in logs, ever. |
| Version control / CI | Git + GitHub | **Keep + GitHub Actions** | CI runs lint, type-check, unit and database tests (PGlite and real PostgreSQL), and the Flutter checks once the app exists. |
| Dev tools | Antigravity + Codex | **Antigravity + Claude Code** | At CIMHANS's request the work is done directly in the repository by Claude Code rather than handed to Codex. `AGENTS.md` is the single instruction file for any person or agent; `CLAUDE.md` imports it. |

---

## 3. Architectural problems and fixes

Each fix is already reflected in the referenced document.

| # | Problem in the plan | Fix | Specified in |
|---|---|---|---|
| A1 | `apps/mobile`, `apps/web`, `apps/admin` would be three Flutter codebases for one product. | **One Flutter app** (`apps/cimhans_care`) built for Android, iOS and web, with three role "shells". The admin shell is optimised for wide screens. | 02, 07 |
| A2 | A `shared/` folder cannot share code between Dart and TypeScript. | Share the **API contract**: the backend exports `contracts/openapi.json`; the Dart client in `packages/cimhans_api` is generated from it. CI fails if the contract is stale. | 02, 04, 07 |
| A3 | The architecture diagram implies separate authentication, notification and audit services (microservices). | **Modular monolith**: one NestJS API with domain modules, plus managed services (Firebase Auth, FCM, Cloud Storage). A separate worker process (same codebase) runs background jobs. | 02 |
| A4 | Role-based access alone cannot express "this parent, this child" or "this therapist, this patient". | **Roles + relationship checks + data classification**, enforced in one server-side access policy, backed by database constraints. | 02, 05 |
| A5 | Three roles do not fit clinic operations (front desk, billing, clinical supervision, trainees). | Keep the **three account types** (parent, therapist, admin) exactly as the plan says, but grant fine-grained **roles and permissions** inside each. The database makes it impossible to give a clinical permission to an admin role or to change an account's type. | 03, 05 |
| A6 | An admin could create a therapist account and assign patients to it, gaining clinical access indirectly. | **Two-person rule**: a therapist account gets clinical access only after a *clinical director* (a therapist account) approves it, and never by self-approval. Assignments are audited. | 03, 05 |
| A7 | "Submit booking request → clinic confirms" and "prevent double bookings" conflict: can two families request the same slot? | A **pending request holds the slot** until the clinic confirms or the hold expires (default 24 h, configurable). A database exclusion constraint prevents any overlap for the therapist and for the patient. **Decision D4.** | 01, 03 |
| A8 | Ongoing therapy is usually a recurring series (e.g. speech therapy twice weekly), not one-off bookings. | `appointment_series` added; packages designed for M08. | 01, 03 |
| A9 | Recurring tasks without an end date would need an unbounded scheduler. | Every task has a due date (≤ 366 days after start); occurrences are generated at assignment; "overdue" is set by a background job. | 01, 03 |
| A10 | Web token storage, logout from all devices and immediate deactivation are unspecified. | No tokens in our own browser storage; the server checks account status and a `tokens_valid_after` timestamp on every request. | 02 |
| A11 | Push notifications could leak therapy details on a locked screen. | Separate lock-screen-safe push text (generic) from in-app text in the `notifications` table. | 03, 06 |
| A12 | Attachments of children (photos/videos) can carry GPS location data and malware. | Allow-listed file types and sizes, metadata (EXIF) stripping, malware scanning, short-lived signed URLs, media consent. | 02, 03 |

---

## 4. Missing requirements (now specified)

### 4.1 Patient journey and workflows

1. **How a family becomes a patient.** The plan requires verified guardians but never says how the
   first visit happens. Defined flow: parent registers → adds child (*prospective*) → may book only
   services flagged *bookable for prospective patients* (e.g. initial consultation) → guardian
   relationship verified in person by front desk → admin activates the patient (patient number
   assigned) → therapists allocated.
2. **Guardianship complexity.** Separated parents, court orders, grandparents as caregivers.
   Each guardian link has its own permissions (book, view reports, message, billing), validity dates,
   verification evidence and revocation.
3. **Adults and older adults** (Psychology & Memory Clinic). v1 is guardian-managed; a family
   member can be the authorised representative of a dependent adult. Independent adult accounts stay
   in "future expansion" but the schema already allows linking a patient record to their own login.
4. **Waiting list, recurring appointments, packages, attendance** — defined (attendance in v1 means
   *patient appointment attendance*; employee attendance stays future).
5. **Cancellation and rescheduling policy** — parents may cancel up to a configurable cut-off
   (default 24 h before); later changes go through the clinic. **Decision D4.**

### 4.2 Clinical governance

6. **Clinical notes lifecycle**: draft → signed (immutable); corrections are signed *amendments*;
   visibility is *author only* or *care team*. Parents never see clinical notes; they see released
   reports.
7. **Supervision**: trainees/interns (`requires_supervision`) need a supervisor's approval before a
   plan or report takes effect. Enforced by a database trigger.
8. **Break-glass access**: a clinical director may open a patient record they are not assigned to
   for a stated reason, time-boxed (≤ 4 h) and audited.
9. **Safeguarding and escalation**: any concern raised in a message, task submission or
   appointment can be escalated (category, severity) to the clinical director; this is not an
   emergency service and the app says so wherever messaging appears.
10. **Clinical approval of materials**: resources attached to tasks must be approved by a clinical
    supervisor.

### 4.3 Privacy, consent and accounts

11. **Versioned consent documents** (privacy notice, terms, treatment, telehealth, media,
    data sharing) with an append-only record of every decision.
12. **Account deletion vs. record retention**: Apple's App Store and Google Play both require apps
    that let users create accounts to also let them start account deletion from inside the app.
    Clinical records must still be retained. Defined: an in-app *privacy request*
    (deletion, access, correction, consent withdrawal, grievance) handled by staff; login data
    removed, clinical record retained for the legal retention period. **Decision D10.**
13. **Directory consent**: staff approve their own photo and bio before they appear; no personal
    phone numbers or emails are ever shown.
14. **App audience**: users are adults (parents, staff). The app is *about* children but not
    *for* children, so it must not be listed as a kids' app.

### 4.4 Non-functional requirements (were absent)

15. Availability target, backup RPO/RTO, performance budgets, supported devices/browsers,
    accessibility level (WCAG 2.2 AA), localisation readiness (all strings externalised from day one,
    even though v1 ships in English), observability without personal data, separate environments
    with synthetic data only outside production. See `01-prd.md` §6.

### 4.5 Design system

16. The four-colour palette has no way to show errors, warnings or success. Added a minimal set of
    **functional colours** (each checked for contrast) that are only ever used together with an icon
    and text. See `06-ui-spec.md` §2.
17. **The official logo files are not in the repository yet.** The app must not ship any substitute.
    **Decision D1.**

### 4.6 Testing gaps

18. Added to the plan's test list: retries/idempotency, Asia/Kolkata date boundaries, concurrent
    booking races (against real PostgreSQL), migration checksum protection, append-only audit
    tables, notification text safety, and a restore drill. See `08-milestones.md`.

---

## 5. Decisions needed from CIMHANS

Defaults let work continue; each must be confirmed before the milestone shown.

| # | Decision | Default used in these documents | Needed by |
|---|---|---|---|
| D1 | Provide official logo files (SVG + 1024 px PNG; symbol-only version for app icons). | Text-only "CIMHANS Care" placeholder and plain black app icons until then; release builds stop without the files, so **nothing ships without the real logo**. | M01-B |
| D2 | Approve hosting provider and region. | Google Cloud `asia-south1` (Mumbai). | M10 (staging by M05) |
| D3 | Approve authentication provider. | Firebase Authentication → Identity Platform. | M02 |
| D4 | Booking policy: do pending requests hold slots, hold length, lead time, how far ahead, parent cancellation cut-off, who confirms. | Hold 24 h; book ≥ 2 h ahead; ≤ 60 days ahead; parents cancel ≥ 24 h before; front desk confirms. | M05 |
| D5 | Service catalogue: session durations, fees, modes, which services parents can book directly, which are open to prospective patients. | Services seeded **without** durations or fees and **not bookable** until configured by CIMHANS. | M05 |
| D6 | Online consultation platform. | Staff-entered meeting links. | M05 |
| D7 | Notification channels: push + in-app + email in v1? SMS/WhatsApp later? (SMS in India needs DLT template registration; WhatsApp needs Meta Business approval.) | Push + in-app + email. | M07 |
| D8 | Guardian verification procedure (which documents, who verifies, how custody orders are handled). | In-person document check by front desk, recorded with method and note. | M04 |
| D9 | Consent texts (privacy notice, terms, treatment, telehealth, media, data sharing) — legal drafting and translation. | Placeholder texts marked "NOT LEGAL TEXT" in development only. | M02 (drafts), M10 (final) |
| D10 | Record retention periods and the account-deletion procedure. | Configurable retention; deletion = deactivate login + erase non-required personal data, retain clinical record. | M07 |
| D11 | Additional staff roles and who holds them (front desk, billing officer, clinical supervisor, clinical director, super admin). | As listed in `05-permissions.md`. | M02 |
| D12 | Messaging policy: who may message whom, response-time expectation, hours. | Parents ↔ assigned therapists and clinic support only; answered during clinic hours; not monitored for emergencies. Since M03 the notice text and the urgent-help numbers (112, Tele-MANAS 14416) are settings, shown as "Not yet confirmed by CIMHANS" until the clinic approves them; no response time is promised. Open, found on a phone in M04: without a connection the app cannot show these numbers, because they come from the clinic's settings through the API. Whether the app keeps the last numbers on the device, or always shows 112, is for the clinic to decide. | M03 (texts), M07 |
| D13 | Clinical-note visibility default (author only vs care team). | Author only; therapist may share with care team per note. | M06 |
| D14 | Payment gateway and GST/invoice-numbering treatment (with the clinic's CA). | Billing records only; real payments disabled until approved. | M08 |
| D15 | Confirm the clinic address (public listings show PIN 500085; company filings show 500072) and opening hours. | Since M03: the details CIMHANS supplied for development (name, address in Kukatpally, phone, email, website, Mon–Fri 9:00–18:00, Sat 9:00–16:00, Sun closed, Asia/Kolkata, in person and online, English, Telugu, Hindi), held in settings and shown as "Not yet confirmed by CIMHANS". The PIN code is left empty until the clinic says which one is right. Opening hours are never used as consultation availability (D5). | M04 |

---

## 6. Items for professional (legal / clinical / security) review

This list identifies topics to review. It is not legal advice.

- **Digital Personal Data Protection Act, 2023 and the DPDP Rules, 2025** — notices, consent,
  children's data and verifiable parental consent (including any exemptions for healthcare
  providers), data-principal rights, breach notification, retention, cross-border transfer
  (e.g. authentication data held by a global provider).
- **Mental Healthcare Act, 2017** — confidentiality of information about a person's mental health
  and who may access it.
- **Professional registration** — how the clinic verifies registration of clinical staff shown as
  "verified" in the directory (e.g. Rehabilitation Council of India registration where applicable).
- **Telehealth** — consent and documentation for online consultations.
- **Billing** — GST treatment of clinical vs training services, invoice numbering, refunds (M08).
- **App store policies** — account deletion, privacy labels / data safety forms, audience settings.
- **Security** — independent penetration test before production (M09).

---

## 7. Top risks

| Risk | Impact | Mitigation |
|---|---|---|
| A parent sees another family's child data. | Severe | Relationship checks in one access policy; negative tests for every patient-scoped endpoint; database constraints; audit of every clinical read. |
| Admin gains clinical access indirectly. | Severe | Account type immutable; clinical permissions cannot be granted to admin roles (database trigger); two-person approval for therapist clinical access. |
| Real patient data reaches a coding assistant, repository or staging. | Severe | `AGENTS.md` rules; synthetic seeds only; production has no seed path for synthetic data and staging never receives production copies. |
| Double bookings under concurrent requests. | High | Exclusion constraints; concurrency test against real PostgreSQL in CI. |
| Scope creep delays the parent–therapist core. | High | Milestones M01–M07 first; billing and analytics in M08; future items stay out of v1. |
| Notification leaks on lock screens. | Medium | Generic push text enforced by the data model and tested. |
| Upgrade debt (NestJS 12 / TypeScript 7). | Low–Medium | Planned upgrade task in M09 with the full test suite as the safety net. |
