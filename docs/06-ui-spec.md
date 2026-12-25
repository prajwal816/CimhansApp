# 06 · UI specification

How CIMHANS Care looks and behaves on phones, tablets and desktop browsers. One Flutter app;
three role shells. Status: **specification** (the Flutter shell is built in M01-B).

## 1. Principles

1. **Calm and plain.** Parents are often tired and worried; screens answer "what do I do next?"
   in plain, warm language without clinical jargon.
2. **Monochrome brand, colour only for meaning.** Black, #171717, #F5F5F5 and white carry the
   brand; the few status colours always come with an icon and a text label.
3. **Nothing is a score.** No percentages presented as progress, no streaks, badges, rankings or
   comparisons between children (PRD §8).
4. **The server decides.** The app hides what the user may not do, but every rule is enforced by
   the API; screens handle `403`/`404` gracefully.
5. **Accessible by default:** WCAG 2.2 AA, large touch targets, text scaling to 200 %.

## 2. Logo and brand

- Use only the **official CIMHANS logo**: a white graphical symbol and white "CIMHANS" lettering on
  black. Never redraw, recolour, stretch, crop, animate or replace it with a generic healthcare
  symbol. Files and rules: `assets/branding/README.md` (decision D1).
- Until CIMHANS supplies the files, development builds show the plain text "CIMHANS Care" in the
  app bar, with no graphic. Release builds must **fail to build** if the official logo files are
  missing (check added in M01-B).
- Placement: on black (app bar of the signed-in shells, splash screen) with clear space of at least
  the height of the lettering on every side. The app icon uses the symbol-only version on black.

## 3. Colour tokens

Light theme is the default; dark theme follows the system setting or the user's choice (PAR-13).
Widgets use tokens from `lib/core/design_system/`, never hex values.

| Token | Light | Dark | Use |
|---|---|---|---|
| `brand` | #000000 | #000000 | App bar, splash, logo background |
| `background` | #F5F5F5 | #000000 | Page background |
| `surface` | #FFFFFF | #171717 | Cards, sheets, dialogs, inputs |
| `textPrimary` | #171717 | #F5F5F5 | Body text, headings |
| `textSecondary` | #525252 | #A3A3A3 | Supporting text, captions |
| `onBrand` | #FFFFFF | #FFFFFF | Text and icons on `brand` |
| `primaryAction` | #171717 (text #FFFFFF) | #F5F5F5 (text #171717) | Filled buttons |
| `outline` | #737373 | #737373 | Input borders, focus-independent boundaries |
| `divider` | #D4D4D4 | #404040 | Decorative separators only |
| `error` | #B91C1C | #F87171 | Errors (with icon + text) |
| `success` | #15803D | #4ADE80 | Completed / confirmed (with icon + text) |
| `warning` | #A16207 | #FBBF24 | Pending / needs attention (with icon + text) |
| `info` | #1D4ED8 | #60A5FA | Links, informational notices |

Contrast (WCAG 2.x formula, computed): body text needs ≥ 4.5:1, large text and component
boundaries ≥ 3:1.

| Foreground on background | Ratio |
|---|---|
| #171717 on #FFFFFF / on #F5F5F5 | 17.93 / 16.44 |
| #FFFFFF on #000000 (logo, app bar) | 21.00 |
| #525252 on #FFFFFF / on #F5F5F5 | 7.81 / 7.17 |
| #737373 on #FFFFFF / on #F5F5F5 (borders only) | 4.74 / 4.35 |
| #B91C1C, #15803D, #A16207, #1D4ED8 on #FFFFFF | 6.47, 5.02, 4.92, 6.70 |
| the same on #F5F5F5 | 5.93, 4.60, 4.52, 6.15 |
| #F5F5F5 / #A3A3A3 on #171717 | 16.44 / 7.11 |
| #F87171, #4ADE80, #FBBF24, #60A5FA on #171717 | 6.48, 10.29, 10.74, 7.05 |
| #737373 on #171717 (borders only) | 3.78 |

Not allowed: #737373 as text on #F5F5F5 (4.35:1), #D4D4D4 for anything that carries meaning
(1.48:1 on white).

## 4. Type, spacing, shape

- **Font:** Noto Sans, with Noto Sans Telugu and Noto Sans Devanagari for Telugu and Hindi
  (SIL Open Font License), bundled in the app; never fetched from a font service at runtime.
  On the web, Flutter would otherwise load fonts and its rendering engine from Google servers;
  `web/flutter_bootstrap.js`, a bundled "Roboto" alias and `--no-web-resources-cdn` prevent
  that, so the app makes no requests to third parties.
- **Scale** (Material 3 roles, sp): headlineMedium 28 · titleLarge 22 · titleMedium 16 (medium) ·
  bodyLarge 16 · bodyMedium 14 · labelLarge 14 (medium) · labelMedium 12. Body text in forms and
  instructions uses bodyLarge. Line height ≥ 1.4 for body text.
- **Spacing:** 4 dp grid (4, 8, 12, 16, 24, 32, 48). Page padding 16 (compact), 24 (medium and up).
- **Shape:** radius 12 for cards and dialogs, 8 for inputs and buttons, full for chips.
- **Elevation:** surfaces are separated by colour and a 1 dp outline rather than heavy shadows.
- **Touch targets:** ≥ 48 × 48 dp, with ≥ 8 dp between targets.

## 5. Layout and navigation

| Width | Layout | Navigation |
|---|---|---|
| < 600 dp (phones) | Single column | Bottom navigation, 4–5 destinations |
| 600–839 dp (small tablets) | One or two columns | Navigation rail |
| 840–1199 dp | Two columns (list + detail) | Extended navigation rail |
| ≥ 1200 dp (desktop) | Content max width 1200 dp, centred | Side navigation drawer, always visible |

After sign-in the app calls `GET /me` and opens the shell for the account type. There is no way
to switch shells; a deep link into another account type's area redirects to the user's home.

| Shell | Destinations (phone) | Under "More" |
|---|---|---|
| Parent | Home · Activities · Appointments · Messages · More | Care team, Directory, Progress, Bills, Support, Settings |
| Therapist | Today · Patients · Review · Appointments · More | Messages, Reports, Availability, Resources, Settings |
| Admin | Overview · Patients · Appointments · Queues · More | Shown by permission: Guardians, Parents, Employees, Allocation, Services, Announcements, Billing, Analytics, Audit log, Settings |

Parents with several children see a **child switcher** at the top of Home, Activities,
Appointments and Progress; the choice persists until changed.

## 6. Key screens

### 6.1 Parent home (PAR-01)

App bar with the logo · child switcher · **Next appointment** card (date and time in clinic time,
therapist, in person/online, "Open session link" when available) · **Due today** activities with a
"Submit" action · counts labelled "Activities: 3 assigned · 5 completed · 2 waiting" (counts of
activities, never a percentage or a judgement) · **Book an appointment** · clinic announcements ·
footer link "Need urgent help?".

*As built in M03:* greeting and a refresh button · the child choice for two or more verified
children (kept in memory for the session, never in browser storage), children still waiting for
verification as a notice, and with no verified child an explanation that the clinic links and
verifies the relationship · **Next appointment** (day and time in IST, service, therapist, in
person or online, status) · **Due today** (activity, due time, status) · this week's counts,
Monday–Sunday: "2 to do · 1 waiting for feedback · 3 done" · **Recent feedback** (kind, author,
date, text) · **Care team** (name, designation, service; never personal contact details) · clinic
announcements · "Need urgent help?" → Support. Not yet, because the screens behind them do not
exist: "Open session link" and **Book an appointment** (M05), **Submit** (M06).

### 6.2 Activity workflow (PAR-05, THR-05, THR-06)

1. Therapist creates a task: title, category, instructions, start and due dates, frequency,
   priority, approved resources, "report required", "review required" → **Save draft** or **Assign**.
2. Parent sees it under Activities (filters: child, therapist, date, status) → opens it →
   instructions, resources, due date → **Submit**: done / partly / not done, date, observations,
   questions, optional approved attachment. Submissions cannot be edited; "Add a correction"
   creates a new one.
3. Therapist's **Review** queue → acknowledge, request revision, request clarification or comment.
4. Parent sees the feedback on the activity and gets a generic push notification.

Status chips: Assigned · Submitted · Reviewed · Needs revision · Completed · Overdue (gentle
wording: "Past due — you can still submit") · Cancelled.

### 6.3 Therapist "Today" (THR-01)

Today's schedule (time, patient, service, status, check-in/start/complete actions) · submissions
awaiting review · active tasks count · assigned patients (search). Supervisors also see items
awaiting their approval.

*As built in M03:* the clinic date · counts of assigned patients, active home activities and
submissions waiting for review · today's appointments (time, patient, service, mode, status) ·
**Waiting for your review** (activity, patient, when sent) · the next seven days · recent
submissions · assigned patients (name, patient number, services; "10 of 14 shown" when there are
more). Without approved clinical access the screen shows a notice and no patient information. Not
yet: check-in/start/complete (M05), reviewing (M06), supervisor approvals (M06), patient search
(M04, with the patient list).

### 6.4 Admin clinic overview (ADM-01)

KPI tiles: registered patients, employees, appointments today, appointments this week, active
tasks (counts only) · **weekly appointment chart**: Monday–Sunday bars (the whole week, never only
the days the opening hours list, so the bars add up to the week's count), confirmed and cancelled
side by side, values labelled on the bars, with a "Show as table" alternative · queues needing
action: pending booking requests, guardian verifications, escalations, privacy requests.
No patient names or clinical information on this screen.

*As built in M03:* every section depends on a permission, so each admin sees only their own work
(a super admin, for example, sees escalations, privacy requests and invitations but no patient
counts): **Patients** (registered, active, prospective) · **Appointments** (today, this week,
today's outcomes, the weekly chart) · **Employees** (active, on leave, therapists with clinical
access) · **Home activities** (active, waiting for review, past due) · **Needs attention**: one
count per queue (booking requests, guardian verifications, escalations, privacy requests, open
staff invitations). Pending booking requests appear only there, not also as a tile. The queue rows
are counts, not links, until the queue screens exist (M04, M05). With no section and no queue:
"Nothing on this overview applies to your role."

### 6.5 Support (PAR-14)

Clinic address, phone and hours (from settings), urgent-help numbers (setting
`support.urgent_help`), and: "Messages are answered during clinic hours. This app is not
monitored for emergencies." The same notice appears at the top of every conversation.

*As built in M03:* under the parent's More (staff have their own channels to the clinic), and
from the home's "Need urgent help?" link. The notice (setting `messaging.notice`) comes
first; then the urgent-help numbers, marked "Not yet confirmed by CIMHANS" while
`support.details_confirmed` is false; then per branch the address, phone, email, website,
consultation modes, languages and opening hours (Monday to Sunday, IST). Details are plain text,
not links, each read together with its label. They are not selectable text: on the web a
selectable text is a text field, which screen readers get without its value, so the numbers
would not be read. Tap-to-call and copy buttons for the contacts are not built yet. When the
clinic information cannot be loaded, the screen still says that the app is not monitored for
emergencies.

### 6.5a Staff idle lock (AUTH-11)

On the web, a staff session ends after `security.staff_idle_lock_minutes` without activity
(`GET /me` → `idleLockMinutes`; development value 30, not a clinic-approved policy). Activity is
any pointer, touch, scroll, key, typing, click or focus on the page, including the clicks a screen
reader sends to the accessibility tree and typing through an on-screen keyboard, which reach no
Flutter pointer or key handler (the web build listens on the page itself). The sign-in belongs
to the whole browser, so activity does too: each tab of the app tells the others when it is in
use (a BroadcastChannel, at most every 10 seconds; the message carries no data and nothing is
stored), and a tab signs out only when no tab has been used for the whole period. The app signs
out and the sign-in screen says why: "You were signed out after 30 minutes without activity." It
is a sign-out rather than a lock screen over the page, so the previous page and its data are
closed. Parents and the phone apps are not affected. Known limits (follow-ups): there is no
warning before the sign-out; browsers without BroadcastChannel count each tab on its own; typing
on a real phone's keyboard is not yet tried. The browser check covers a click on the
accessibility tree and activity in another tab.

### 6.6 Sign-in and accounts (AUTH-01…09, AUTH-14)

The server decides every step: at each start of the app and after each sign-in, `GET /me` says
what is missing, and the app opens that screen and no other.

| Situation | Screen |
|---|---|
| Not signed in | Welcome: **Sign in**, **Create a parent account**, and "Clinic staff join through the invitation link the clinic sends them." |
| Email address not confirmed | "Confirm your email address": **I've opened the link**, **Send the email again** |
| Parent signed in, no account yet | "Your details": full name, mobile number with the country code, the required documents (placeholder texts marked NOT LEGAL TEXT until D9) and one checkbox to accept them → **Create account** |
| Invitation link | "Join CIMHANS Care": **Create sign-in** or **I already have a sign-in**; once the address is confirmed, the documents → **Accept invitation** |
| Staff without a second factor | "Add a second step to signing in": mobile number → **Send code** → the 6-digit code → **Confirm**. Comes before new document versions. |
| Staff signing in | After the password, "Enter your code", naming the masked number the code went to |
| New document versions | "Updated documents": only the documents not yet accepted → **Accept and continue** |
| Account not active, or it cannot be loaded | "We couldn't open your account" with the reason, a retry and the reference (§7) |
| Everything in place | The shell for the account type (§5) |

Password reset answers the same whether or not the address has a sign-in, so that nobody can
find out who has an account. Settings shows the account and offers **Sign out** and **Sign out
of all devices** (with a confirmation dialog). After that, or when the server ends a sign-in, the
sign-in screen says "You were signed out. Please sign in again."

Settings also has **Second step at sign-in**: the last four digits of the number that gets the
codes. Staff see that they always need it. Parents may **Add a second step** (the same number →
code form as staff) and **Remove the second step** (with a confirmation dialog; they may have to
sign in again).

**Privacy and data** (AUTH-13; every account with `privacy.submit_own`) opens **Privacy
requests**: the person's own requests, newest first (kind, status chip, sent and closed date and
time in Asia/Kolkata, their own text, the reference with **Copy reference**), **Show earlier
requests**, and **New request**. Each line of a request is read on its own by screen readers;
copying says "Reference copied" only once the device has accepted it. The form offers the five kinds of AUTH-13 (a copy of my information, correct my
information, delete my account, withdraw a consent, a complaint) and optional details of at most
4,000 characters, with the advice to leave out health and therapy details because administrators
read the requests. Asking to delete the account is confirmed in a dialog; nothing is deleted
then. After sending, the form gives way to the recorded request and its reference, so it cannot be
sent twice. A notice marked NOT LEGAL TEXT says that the clinic has not yet confirmed how it
handles requests or how long they take (D10): the app promises no response time.

### 6.7 Clinic management (M04)

*As built in M04* (the shells are unchanged; brief `milestone-briefs/m04-clinic-management.md`):

| Account type | Where | Screens |
|---|---|---|
| Parent | Home → **Your children** | List of children with the request status (pending, rejected and revoked requests show the status only); **Register a child** (first and last name, date of birth, language, relationship; the details are shown once more, read-only, before sending); child profile (patient number, status, the four permissions as Yes/No, other guardians, services, care team) |
| Parent | More → Care team, Directory | Care team of the chosen child (names, roles, services; no contact details) · Directory of approved profiles (search by name, filters for specialisation, service and language; booking waits for M05 and says so). A profile opens below the page it was opened from (Directory, Care team or the child's profile), and back returns there |
| Therapist | Patients tab | **My Patients** (search, service filter; only active assignments with approved clinical access) · patient overview (administrative details, the verified guardians with their contact details only where the link allows messages, services; the sections of later milestones named as such) |
| Therapist | Settings → Professional profile | The published profile and one proposed change at a time, live after the clinic approves it |
| Therapist (clinical director) | More → Clinical access | Approve or revoke therapists' clinical access (never their own) and grant clinical roles |
| Admin | Patients tab | Patient list (search, status filter), register, patient record with lifecycle actions (activate, hold, resume, discharge, readmit, archive), guardians and assignments; never clinical content |
| Admin | Queues tab | The work queues: guardian verifications and profile changes open their screens; later queues say which milestone brings them |
| Admin | More → Guardians, Parents | Verification queue (oldest first; method and note required; the four permissions set one by one; reject and revoke need a reason) · parent accounts (suspend, reactivate, deactivate) |
| Admin | More → Employees | List, add an employee (the notice that a profile grants nothing yet), employee record (employment, services, credentials, directory publication, invitation, account status, roles) and profile changes to approve or reject |
| Admin | More → Allocation | Assignments (active and ended), assign in three steps (patient, service, therapist), end and transfer with a reason. From a patient's record the same form opens below the record, with the patient chosen and texts that ask only for the service and the therapist, and returns there |
| Admin | More → Services | Catalogue (the D5 notice; "No duration set · Fee not published" where CIMHANS has not configured a service) and the service form; parent booking cannot be turned on for an unconfigured service |
| Admin | Settings → Clinic, Roles and access | Clinic details marked "Not confirmed by CIMHANS" until CIMHANS confirms them, branches, opening hours, holidays · roles and who holds them (M02 endpoints) |
| Admin (super admin) | More → Audit log | Search by action, category, outcome, person, patient and dates; every search is itself audited; CSV export after a recent sign-in, on the web only (phones say it is available on the web) |

Every list has loading, empty, error and "not found" states; actions that end or revoke
something confirm first and name the consequence; a change refused because the record changed
meanwhile says so (`412`). After a change, the lists beneath the page and in other tabs load
again, and so do the dashboards.

## 7. States and messages

| State | Behaviour |
|---|---|
| Loading | Skeletons in the shape of the content; no spinners longer than 1 s without text |
| Empty | One sentence explaining what will appear and, if useful, one action |
| Error | The problem's `title`; a retry button; "Reference: <requestId>" in small text for support |
| Not found / no access | "We couldn't find this." — never reveals whether the record exists |
| Offline | Banner; cached screens stay readable; writes are disabled, not queued |
| Session ended | Return to sign-in; no data left on screen |
| Consent required | Consent review screen before anything else (AUTH-14) |
| Destructive or final actions | Confirmation dialog naming the consequence ("Signing makes this note permanent.") |

## 8. Accessibility checklist (every screen)

- Semantic labels on every control and image (logo: "CIMHANS"); decorative images excluded.
- Logical focus order; visible focus indicator (2 dp outline in `textPrimary`).
- Works at 200 % text scale without clipping or horizontal scrolling on phones.
- Navigation labels (bottom bar, rail, side navigation) grow only up to 130 %, as in Material's
  navigation bar, so that the bar keeps its layout; page content follows the full text scale.
  A label that still does not fit its bar destination is shrunk until it fits, never cut or
  broken inside a word; its tooltip and screen-reader label carry the full text.
- Status never shown by colour alone (icon + text).
- Charts have a table alternative; numbers are announced with their labels.
- Respects "reduce motion"; no auto-playing media.
- Status changes are announced to screen readers (live regions / `SemanticsService.announce`).
- Page and section headings are their own nodes (heading levels 1 and 2), so a heading never
  merges with the only control of its section; anything tappable (cards, rows, the date field)
  is announced as a button (M04, found with the browser check).
- A heading is read before the text of its section: a section's content is a group of separate
  nodes in the order shown, never text merged into the card or list item around it (M04, found
  on a phone; the accessibility tests check it with `test/helpers/heading_order.dart`).

## 9. Language and localisation

- Every string in ARB files (`lib/l10n/`), English first; Telugu and Hindi later. No concatenated
  sentences; ICU plurals and placeholders.
- Dates and times shown in Asia/Kolkata, formatted for the user's language
  ("Mon 21 Dec, 10:00 am"). Dates are written day first, also when typed: the date picker uses
  the language as written in India ("dd/mm/yyyy" in English). A typed date asks for a text
  keyboard: a phone's date keyboard may offer digits only, without the "/" (found on a Galaxy
  A34).
- Lock-screen notifications: "CIMHANS Care — You have a new update." Details only in the app.

## 10. Quality gates for UI work

- Golden tests for the design-system components (light and dark, text scale 1.0 and 2.0).
- Widget tests for every screen's states (loading, empty, error, content).
- No hex colours or font sizes outside the design-system folder (checked in review, and by a lint
  rule when available).
