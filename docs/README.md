# Documents

Read in this order the first time. Each document names its status; the code and SQL are
authoritative where a document describes something already implemented.

| # | Document | For | Contents |
|---|---|---|---|
| 00 | [Plan review](00-plan-review.md) | CIMHANS, everyone | What the master plan was missing, how it was resolved, **decisions D1–D15** for CIMHANS, items for professional review |
| 01 | [PRD](01-prd.md) | Everyone | Users, scope per milestone, requirements with IDs, business rules and state machines, safety rules |
| 02 | [Architecture](02-architecture.md) | Developers | Containers, backend pipeline, data access, auth, files, notifications, environments, ADRs |
| 03 | [Database schema](03-database-schema.md) | Developers | Conventions, error codes, tables, state machines, protections, seeds, how to change the schema |
| 04 | [API specification](04-api-spec.md) | Developers | API conventions, errors, endpoint plan per milestone, open design items |
| 05 | [Permissions](05-permissions.md) | CIMHANS, developers | Roles, the permission matrix, relationship rules, open questions |
| 06 | [UI specification](06-ui-spec.md) | Designers, developers | Logo rules, colour tokens with contrast, type, layouts, key screens, accessibility |
| 07 | [Repository structure](07-directory-structure.md) | Developers | Where everything lives |
| 08 | [Milestones](08-milestones.md) | Everyone | Status, acceptance criteria, definition of done, Git workflow |
| — | [Milestone briefs](milestone-briefs/README.md) | Developers | Step-by-step implementation checklists, written when each milestone starts |
| — | [Decisions](decisions/) | CIMHANS, developers | Decision records too long for the log in `02-architecture.md` §12 (ADR-020: second factor and App Check) |
| — | [Operations](operations/) | Developers, whoever runs the deployment | How to operate the system safely, e.g. [PostgreSQL logging and privacy](operations/postgresql-logging.md) (recommended settings, verified with synthetic values) and [testing the development app on an Android phone](operations/android-device-testing.md); the [security backlog](operations/security-backlog.md) (known items awaiting a decision or a later milestone) |
| — | [Reports](reports/) | Everyone | Verification reports: the M02.5 engineering verification with the M03 recommendation, the M03 integration and dashboard report, the M03.5 physical Android verification and the [M04 clinic management report](reports/M04_CLINIC_MANAGEMENT_IMPLEMENTATION_REPORT.md) |

Rules for changing the code: [`../AGENTS.md`](../AGENTS.md).
