# Milestone briefs

Step-by-step implementation checklists. A brief is written when its milestone starts, from the
acceptance criteria in `../08-milestones.md`, and is followed by whoever builds the milestone.
`AGENTS.md` rules take precedence over anything in a brief.

| Milestone | Brief | Needs from CIMHANS |
|---|---|---|
| M01-B | [m01b-flutter-shell.md](m01b-flutter-shell.md) | Logo files (D1) before any release build; application id before M10 |
| M02 | [m02-authentication.md](m02-authentication.md) | D3 sign-in provider; D9 draft consent texts (placeholders allowed outside production) |
| M03 | [m03-dashboards.md](m03-dashboards.md) | D15 clinic details, D12 support content and the staff idle-lock time (marked as unconfirmed until then) |
| M04 | [m04-clinic-management.md](m04-clinic-management.md) | D5 service durations, fees and booking flags; D8 guardian verification procedure; D15 clinic details (all marked as unconfirmed until then) |
| M05–M10 | Written when each milestone starts | See the decision column of `../08-milestones.md` |

Rules for using a brief:

1. One milestone at a time, in order; the previous milestone's acceptance criteria must pass.
2. Never add real patient, parent or employee data, real credentials or production URLs to a
   brief, a test or a conversation with an AI assistant.
3. "Stub", "placeholder" and "not verified" items in a milestone report are open work.
4. Any clinic decision assumed during the work is listed in the report and confirmed with CIMHANS
   before release.
