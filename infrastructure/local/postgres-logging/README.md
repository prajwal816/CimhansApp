# PostgreSQL logging check

`check-logging.mjs` shows what a PostgreSQL 17 server writes to its log when statements fail or
are logged for their duration. It compares PostgreSQL's defaults with the production settings
recommended in [`docs/operations/postgresql-logging.md`](../../../docs/operations/postgresql-logging.md).
It uses synthetic values only. Each value carries a marker (`synthetic-<profile>-<case>-<run>`),
so the check can tell whether the value reached the log.

It runs in CI as the job `postgres-logging`, against a throwaway `postgres:17-alpine` container
that the job starts and the runner discards. It changes settings for its own sessions only, with
one exception: a session cannot turn connection logging on for itself (`-c log_connections=on` at
session start is applied after the connection is logged), so the `connection` case turns it on
for the whole server with `ALTER SYSTEM` for a moment and resets it. That is one more reason to
use only a throwaway server.

## Running it yourself

You need a PostgreSQL 17 server that holds no real data, whose log you can read, and a superuser
connection to it. With Docker:

```bash
# a new container, not one you use for other work; trust authentication, local port only
docker run -d --rm --name logging-check-local -p 127.0.0.1:55432:5432 \
  -e POSTGRES_HOST_AUTH_METHOD=trust postgres:17-alpine
(cd backend && npm ci)       # once: the check uses the backend's PostgreSQL client
node infrastructure/local/postgres-logging/check-logging.mjs run \
  --url postgres://postgres@127.0.0.1:55432/postgres --manifest logging-check.json
docker logs logging-check-local > postgres.log 2>&1
node infrastructure/local/postgres-logging/check-logging.mjs verify \
  --manifest logging-check.json --log postgres.log
docker stop logging-check-local
```

If the server needs a moment to start, `run` keeps trying to connect for up to 30 seconds.
`logging-check.json` and `postgres.log` hold only the synthetic values; delete them afterwards.

## The cases

| Case | Where PostgreSQL may log the value | Defaults | Recommended production settings |
|---|---|---|---|
| `unique` | DETAIL of a duplicate-key error (`Key (email)=(…)`) | logged | not logged (`log_error_verbosity = terse`) |
| `check` | DETAIL of a check-constraint error (`Failing row contains (…)`) | logged | not logged (`terse`) |
| `literal` | STATEMENT line of a failing statement with a value written into its SQL | logged | not logged (`log_min_error_statement = panic`) |
| `cast` | the error message itself (`invalid input syntax for type uuid: "…"`) | logged | **still logged**: no setting removes it; the API validates input before it reaches SQL |
| `slow` | bind parameters of a statement logged for its duration | logged | not logged (`log_parameter_max_length = 0`, and `terse`) |
| `password` | the statement itself, when `log_statement = ddl` logs `CREATE ROLE … PASSWORD '…'` | logged (the case turns on `ddl`) | **still logged** with `ddl`: hence `log_statement = none`, and passwords never set with SQL |
| `connection` | a new session's application name when `log_connections` is on (a server setting) | not logged (off) | logged (on): user, database, application name; no values |

`verify` exits with 1 if any case differs from this table, or if the log does not contain the
check's own errors (the wrong server's log).
