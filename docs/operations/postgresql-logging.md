# PostgreSQL logging and privacy

**Status:** review and recommendation, pre-M03 integration (Phase G). No production database
exists yet, and no infrastructure was changed. The production settings are applied with the
deployment (M10), once hosting is decided (D2). They need the professional security and privacy
review of M09/M10 before any production use.

Sources: the PostgreSQL 17 documentation, [Error Reporting and
Logging](https://www.postgresql.org/docs/17/runtime-config-logging.html),
[CREATE ROLE](https://www.postgresql.org/docs/17/sql-createrole.html) and
[pg_stat_statements](https://www.postgresql.org/docs/17/pgstatstatements.html). Quotations
below come from these pages.

## 1. Why the server log matters

The database server's log sits outside the application's access control. Under the proposed
hosting (D2), Cloud SQL sends it to Cloud Logging, where different people may read it under
different retention rules. The rule for every log in this system is the same as AGENTS.md states
for the API: **ids, never names, contact details, clinical text or tokens.** No single setting
achieves that (section 4). It takes the application's own rules, the server settings, and control
over who can read the logs and for how long.

## 2. Where values can reach the PostgreSQL server log

| Path | PostgreSQL 17 default | Example |
|---|---|---|
| DETAIL of an error | logged (`log_error_verbosity = default`) | `Key (email)=(…) already exists.`; `Failing row contains (…)`, which is the whole row |
| The error message itself | always logged | `invalid input syntax for type uuid: "…"` |
| STATEMENT line of a failing statement | logged: "The default is ERROR, which means statements causing errors, log messages, fatal errors, or panics will be logged." | values written into the SQL text appear here; placeholders (`$1`) do not |
| Statement logging | off (`log_statement = none`) | "Logged statements might reveal sensitive data and even contain plaintext passwords." With the extended protocol, "values of the Bind parameters are included". |
| Statements logged for their duration | off (`log_min_duration_statement = -1`) | when on, bind parameters are logged in full: for `log_parameter_max_length`, "-1 (the default) allows bind parameters to be logged in full" |
| Bind parameters in error messages | off: "Zero (the default) disables including bind parameters in error messages" (`log_parameter_max_length_on_error`) | |
| Role passwords | in the statement, if statements are logged | CREATE ROLE: "The password will be transmitted to the server in cleartext, and it might also be logged in the client's command history or the server log." |
| Connections | off (`log_connections`, `log_disconnections`) | user, database, application name, client address; no data values |

## 3. What the application already does

Verified in the code on 2026-12-23. The tests named here run in CI.

- **SQL is parameterised** (Kysely; AGENTS.md §4). Statement text carries `$1`, `$2`, …, never
  values, so a STATEMENT line from the API holds no personal data.
- **Input is validated before it reaches SQL.** DTOs refuse unknown fields and check formats such
  as UUIDs. This keeps the API's input out of the "cast" path above, where no server setting helps.
- **Database errors never reach callers.** `database-error-mapper.ts` maps a SQLSTATE to a fixed
  message (`database-error-mapper.spec.ts`: "never copies the database message into the API
  error"). Unexpected errors answer a generic 500 (`http.spec.ts`: "hides the cause of
  unexpected errors from the caller").
- **The API's own error log** (`problem-details.filter.ts`) records 5xx errors only: the request
  id, the error's name and message, and its stack. The text passes through `redact()` first,
  which removes bearer tokens, email addresses and phone numbers (`redact.spec.ts`). PostgreSQL's
  DETAIL is not part of the message (node-postgres keeps it in `error.detail`), so it is never
  logged. Request bodies, query strings and headers are not logged at all. `redact()` is a last
  line of defence: it does not recognise names or free text.
- **Our own database errors carry ids and codes only.** Every `raise` in the migrations was
  reviewed (0001–0008; 0009 and 0010 have none). The values they put into messages are ids, statuses, role and permission keys,
  service codes, account types, table names and operation names. None is a name, contact detail
  or clinical text. New migrations must keep to this.
- **Connections name themselves:** `cimhans-care-api` (default), `-migrate`, `-seed`,
  `-bootstrap` (`core/database/database.ts`, `cli/*`). Logs can tell the API from a person's
  session.
- **The audit trail is in the database** (`audit_logs`, append-only), not in the server log. Reads
  of restricted clinical data and every denied patient-scoped request are recorded there, with
  the actor.

## 4. Recommended settings

| Setting | PostgreSQL 17 default | Development | Test and CI | Production (M10) |
|---|---|---|---|---|
| `log_error_verbosity` | `default` | default | default | **`terse`**: "TERSE excludes the logging of DETAIL, HINT, QUERY, and CONTEXT error information." This removes key values and failing rows. |
| `log_min_error_statement` | `error` | default | default | **`panic`**: "To effectively turn off logging of failing statements, set this parameter to PANIC." Covers a person's SQL session with values typed in. |
| `log_statement` | `none` | default; `all` only briefly, for debugging with synthetic data | default | **`none`**. `ddl` would log `CREATE/ALTER ROLE … PASSWORD '…'` in plain text. Migrations are already recorded by the migration runner, with checksums. |
| `log_min_duration_statement` | `-1` (off) | default | default | **`-1`**; find slow queries with `pg_stat_statements`. If it is ever turned on: only together with the two settings below and `terse`. |
| `log_parameter_max_length` | `-1` (in full) | default | default | **`0`**: "Zero disables logging of bind parameters for non-error statement logs." |
| `log_parameter_max_length_on_error` | `0` | default | default | **`0`** (keep) |
| `log_connections`, `log_disconnections` | `off` | default | default | **`on`**, for the server (a database flag): who connected, from where, and for how long; no data values. A session cannot turn it on for itself: with `-c log_connections=on` at session start, the first CI run of the check found that session's connection not logged. |
| `log_line_prefix` | `'%m [%p] '` | default | default | where the format can be chosen: **`'%m [%p] %q%u@%d %a %e '`**, adding the user, database, application name and SQLSTATE (`%e`), enough to triage without DETAIL |
| `log_lock_waits` | `off` | default | default | **`on`** (with `panic` above, no statement text is attached) |
| `log_checkpoints` | `on` | default | default | `on` (keep) |
| `log_temp_files` | `-1` | default | default | `-1` until there is a reason; no values when on, with `panic` above |
| `log_autovacuum_min_duration` | `10min` | default | default | default |
| `pg_stat_statements` | not loaded | not needed | not needed | **on** for performance monitoring: "the constant is replaced by a parameter symbol, such as $1" |

Development runs on PGlite, which writes no server log, or on the local PostgreSQL 17 of
`infrastructure/local/compose.yaml`. All data there is synthetic, so the defaults are fine.

Under the proposed hosting (D2), Cloud SQL sets these as database flags. When the instance is
created, check each flag against Cloud SQL's list of supported flags, and record the values used
in the infrastructure code (`infrastructure/gcp/`, M10).

**What the production settings cost.** Failing statements are no longer in the server log, and
errors lose their DETAIL. A failure is then traced by the API's request id, the stack in the
API's error log, the SQLSTATE and the constraint name (both still in the message). If an operator
needs more while investigating, raise the verbosity for that session only, with synthetic or
de-identified data.

**What the settings cannot do.** A value PostgreSQL cannot read as the type asked for appears in
the error message itself, whatever the settings. The `cast` case in section 6 shows it. The
controls for that are the application's input validation, restricted access to the logs, and a
short retention.

## 5. Rules for people who run the database

- Never set a role password with an SQL statement in a logged session. Use the provider's console
  or API, or psql's `\password`, which sends a hashed password.
- No manual SQL with personal data in literals. Where it cannot be avoided, the production
  settings keep the STATEMENT line out of the log (`log_min_error_statement = panic`), but an
  error message can still hold a value.
- Decide with CIMHANS who may read the database logs (fewer people than the application's admins;
  never parents or clinicians through the app) and for how long they are kept. This belongs to the
  M10 sign-offs.
- Alert on SQLSTATE classes rather than on message text: `28xxx` (authorisation), `42501`
  (insufficient privilege), and the database's own rule codes `CH0xx`.
- `pgaudit` is not needed at first: the application's audit trail covers clinical reads and
  denials. If it is added later (for example for DDL and role changes), use its own documentation,
  and do not log statement parameters with it.
- Monitoring: the API logs and the database logs go to the same place (Cloud Logging and Error
  Reporting under D2). No third-party monitoring service without the external-service privacy
  review (decision tracking, §9.5).

## 6. Verification with synthetic values

`infrastructure/local/postgres-logging/check-logging.mjs` runs statements with marked synthetic
values twice: once with PostgreSQL's defaults and once with the production settings above, each
set for its own sessions only. It then reads the server log and checks, case by case, whether
each value reached the log. The CI job `postgres-logging` runs it on every pull request against a
throwaway `postgres:17-alpine` container. How to run it yourself is in its README.

Expected results, which the check enforces:

| Case | Defaults | Production settings |
|---|---|---|
| duplicate key (`unique`) | value logged (DETAIL) | not logged |
| check constraint (`check`) | whole row logged (DETAIL) | not logged |
| literal in a failing statement (`literal`) | logged (STATEMENT) | not logged |
| unreadable cast (`cast`) | logged (message) | **still logged** |
| duration logging (`slow`) | bind parameters logged | not logged |
| role password with `log_statement = ddl` (`password`) | logged | **still logged** with `ddl` |
| connection (`connection`) | not logged | logged: application name, no values |

Results on GitHub Actions: see the M03 report, section G
(`docs/reports/M03_INTEGRATION_AND_DASHBOARD_IMPLEMENTATION_REPORT.md`).

## 7. Open

- Apply and record the production settings when the database is created (M10, D2). Then run the
  same check against the staging instance with synthetic data, reading its log through the
  provider.
- Log access and retention: a CIMHANS decision (M10 sign-offs).
- Error Reporting scrubbing for API logs: configured with the deployment.
- Professional review of this configuration (M09/M10).
