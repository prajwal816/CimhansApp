# Milestone brief · M03 Dashboards

Work in the repository root on branch `m03-role-dashboards` (from `pre-m03-integration`).
`AGENTS.md` rules apply and take precedence.

## Goal

The first screen of each account type, built on real, authorised data: the parent home with a
child switcher, the therapist's "Today", the admin clinic overview, the clinic information and
support screen, and the idle lock for staff web sessions. Requirements PAR-01, PAR-02, PAR-14,
THR-01, ADM-01, AUTH-11; acceptance criteria D1–D6 in `docs/08-milestones.md`.

Not in M03: booking (M05), the activity and review workflows (M06), messaging and announcements
editing (M07), patient, employee and guardian management (M04). Their entry points appear only
when the screens behind them exist: no button leads nowhere.

## Read first

- `docs/08-milestones.md` § M03; `docs/01-prd.md` PAR-01, PAR-02, PAR-14, THR-01, ADM-01, AUTH-11
  and §8 (content and safety rules)
- `docs/06-ui-spec.md` §1, §5, §6.1, §6.3–6.5, §7, §8; `docs/04-api-spec.md` § M03
- `docs/05-permissions.md`; `database/seed/reference/`; `database/seed/dev/`

## Decisions assumed for M03 (confirm with CIMHANS)

| Item | What M03 does until CIMHANS decides |
|---|---|
| D15 clinic details | Name, address, phone, email, website, modes and languages as supplied for development, in reference seed `0002`; the PIN code stays **empty** because two official addresses conflict (500072 company filings, 500085 public listing). `clinic.details_confirmed = false`: the app marks the details "not yet confirmed by CIMHANS". |
| D12 support content | The urgent-help numbers of reference seed `0001` (112, Tele-MANAS 14416) and the notice of `06-ui-spec.md` §6.5 stay; `support.details_confirmed = false` marks them as not confirmed. No response times are promised. |
| AUTH-11 idle lock | `security.staff_idle_lock_minutes = 30`, the requirement's default. It is a development value, not a clinic-approved policy. |
| Parent activity counts | Counts of this week's activity occurrences (Monday–Sunday, clinic time) in three buckets that do not overlap: to do (assigned, overdue, needs revision), waiting for feedback (submitted), done (reviewed, completed). Never a percentage. |
| Admin overview | Sections by permission (below), not one permission for the whole screen: a super admin holds no `patients.view_admin` but handles privacy requests and escalations. |
| Therapist schedule | Appointments of patients the therapist is currently assigned to (with approved clinical access), as for every other patient record. |

## Backend steps

1. Reference seed `0002_clinic_contact_and_policies.sql` (D15, D12, AUTH-11 settings, PIN cleared
   while unconfirmed) and dev seed `0003_synthetic_dashboards.sql` (a second verified family with
   two children, the trainee therapist's patient, appointments today and this week, a pending
   request, a submission awaiting review, a staff announcement).
2. `GET /clinic` (public): clinic name, branches with address and hours, active services, urgent
   help, messaging notice, confirmation flags.
3. `GET /announcements` (authenticated): published, current, for the caller's audience and branch.
4. `GET /parent/dashboard?patientId=` (`children.view_own`): linked children (verified and
   pending) and, for the selected verified child, this week's counts, the next appointment,
   activities due today, recent feedback and the care team. Another family's child → `404`
   (audited).
5. `GET /therapist/dashboard` (`patients.view_assigned`): clinical access status, assigned
   patients, today's schedule, upcoming appointments, active task count, submissions awaiting
   review, recent submissions.
6. `GET /admin/dashboard` (authenticated, admin accounts only, else `403`): sections by permission
   — patients (`patients.view_admin`), employees (`employees.manage`), appointments with the weekly
   chart (`appointments.manage_all`), therapy activity totals (`tasks.view_aggregates`), queues
   (guardian verifications `guardians.verify`, booking requests `appointments.manage_all`,
   escalations `escalations.handle_admin`, privacy requests `privacy_requests.manage`, open
   invitations `invitations.manage`). Counts only, never names or clinical content.
7. `GET /me` gains `idleLockMinutes` (staff: the setting; parents: `null`).
8. Tests: every endpoint with 401, 403 (missing permission, wrong account type), 404 (no
   relationship) and isolation between two families and two therapists; a response-shape test
   that no field is a percentage, score, rank or comparison (D3).
9. `npm run openapi:export`, `npm run docs:routes`; `docs/04-api-spec.md` M03 table.

## Flutter steps

10. Regenerate the API client (`tool/generate_api_client.sh`).
11. Shared dashboard parts: page header, section, count tile, appointment summary, item lists,
    states (loading, empty, error with retry); clinic data provider.
12. Parent home (child switcher kept in memory only), therapist "Today", admin overview (bar chart
    with "Show as table"), Support screen (§6.5) under the parent's More, as the navigation table of
    `06-ui-spec.md` §5 has it (staff reach the clinic through their own channels).
13. Staff idle lock on the web: sign out after the configured idle time, notice on the sign-in
    screen.
14. Tests: routing per account type, states, child switching without mixing data, sign-out
    clearing data, accessibility (light, dark, 200 % text), widths 320–1440, goldens.
15. Web check flows per account type; Android run on the phone when it is connected.

## Progress

Updated as steps are committed. If work stops, continue at the first step not marked done.

| Step | Status |
|---|---|
| 1 Seeds | done |
| 2–9 Backend | done: endpoints, tests (`test/e2e/clinic`, `announcements`, `dashboards`, `me`), contract, `04-api-spec.md` |
| 10 API client | done |
| 11–14 App | done: shared parts, the three dashboards, Support, idle lock (web), tests (unit, widget, routing, accessibility, widths 320–1440 at 100 % and 200 % text, goldens); `06-ui-spec.md` "as built" notes |
| 15 Web check, Android | web check done: flows `home`, `today`, `overview`, all earlier flows re-run (the privacy flow led to the screen reader fix of the request card and the support screen); Android not run in M03: no Android SDK or connected phone on the development machine (`docs/reports/M03_INTEGRATION_AND_DASHBOARD_IMPLEMENTATION_REPORT.md`, section C); run on a Galaxy A34 in M03.5, with every web check flow on PostgreSQL 17 (`docs/reports/M03_5_PHYSICAL_ANDROID_VERIFICATION_REPORT.md`) |
| 16 Report, pull request | done: PostgreSQL logging review (`docs/operations/postgresql-logging.md`), decision status, final report (`docs/reports/M03_INTEGRATION_AND_DASHBOARD_IMPLEMENTATION_REPORT.md`, verdict M03 CONDITIONALLY COMPLETE), pull request #6 with CI passing |
