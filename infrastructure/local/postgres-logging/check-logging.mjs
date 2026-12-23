#!/usr/bin/env node
// Checks what PostgreSQL 17 writes to its server log when statements fail or are logged for their
// duration: PostgreSQL's defaults against the production settings recommended in
// docs/operations/postgresql-logging.md. Synthetic values only. Each value carries a marker, so the
// check can tell whether it reached the log.
//
//   node check-logging.mjs run --url postgres://postgres@127.0.0.1:5432/postgres --manifest run.json
//   docker logs <container> > server.log 2>&1
//   node check-logging.mjs verify --manifest run.json --log server.log
//
// Use a throwaway PostgreSQL 17 server whose log you can read (CI job postgres-logging starts
// one), never a database with real data. The connection must be a superuser's. Settings are
// changed for each session only, except connection logging: a session cannot turn that on for
// itself, so the connection case turns it on for the whole server for a moment (ALTER SYSTEM)
// and resets it afterwards.
import { readFileSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { parseArgs } from 'node:util';

const REPO = resolve(dirname(fileURLToPath(import.meta.url)), '../../..');
const { Client } = createRequire(join(REPO, 'backend', 'package.json'))('pg');

const { positionals, values: options } = parseArgs({
  allowPositionals: true,
  options: {
    url: { type: 'string' },
    manifest: { type: 'string' },
    log: { type: 'string' },
  },
});

// The settings the profiles are about. A new session has the server's values: PostgreSQL's
// defaults on a fresh server. "production" changes them for its own sessions, as the
// recommendation would for the whole server.
const SETTINGS = [
  'log_error_verbosity',
  'log_min_error_statement',
  'log_parameter_max_length',
  'log_parameter_max_length_on_error',
  'log_statement',
  'log_min_duration_statement',
  'log_connections',
];

const PROFILES = {
  defaults: { settings: {}, server: {} },
  production: {
    settings: {
      log_error_verbosity: 'terse',
      log_min_error_statement: 'panic',
      log_parameter_max_length: '0',
      log_parameter_max_length_on_error: '0',
      log_statement: 'none',
    },
    // Server settings: "-c log_connections=on" at session start does not log that session's own
    // connection, because the option is applied after the connection is logged (first CI run).
    server: { log_connections: 'on', log_disconnections: 'on' },
  },
};

// Each case puts its marker where PostgreSQL might log it. expect: whether the marker should be in
// the server log under each profile.
const CASES = [
  {
    name: 'unique',
    what: 'duplicate key: the key value is in the DETAIL line',
    expect: { defaults: true, production: false },
    async run(client, marker) {
      await client.query('create temp table logging_check_unique (email text unique)');
      const email = `sample.${marker}@example.com`;
      await client.query('insert into logging_check_unique values ($1)', [email]);
      await expectError(client.query('insert into logging_check_unique values ($1)', [email]), '23505');
    },
  },
  {
    name: 'check',
    what: 'check constraint: the whole row is in the DETAIL line',
    expect: { defaults: true, production: false },
    async run(client, marker) {
      await client.query('create temp table logging_check_rule (note text check (length(note) < 5))');
      await expectError(client.query('insert into logging_check_rule values ($1)', [marker]), '23514');
    },
  },
  {
    name: 'literal',
    what: 'value written into the SQL of a failing statement: in the STATEMENT line',
    expect: { defaults: true, production: false },
    async run(client, marker) {
      // The API never does this (its SQL is parameterised); a person typing SQL might.
      await expectError(client.query(`select '${marker}' as note, 1 / 0`), '22012');
    },
  },
  {
    name: 'cast',
    what: 'value PostgreSQL cannot read as the type asked for: in the error message itself',
    expect: { defaults: true, production: true },
    async run(client, marker) {
      await expectError(client.query('select $1::uuid', [marker]), '22P02');
    },
  },
  {
    name: 'slow',
    what: 'statement logged for its duration: its bind parameters',
    expect: { defaults: true, production: false },
    async run(client, marker) {
      // As if slow-statement logging were turned on with a threshold every statement exceeds.
      await client.query("select set_config('log_min_duration_statement', '0', false)");
      await client.query('select $1::text as note', [marker]);
      await client.query("select set_config('log_min_duration_statement', '-1', false)");
    },
  },
  {
    name: 'password',
    what: 'role password set with SQL while log_statement = ddl: the statement, password and all',
    expect: { defaults: true, production: true },
    async run(client, marker) {
      // As if DDL statements were logged (log_statement = ddl); no other setting hides them.
      await client.query("select set_config('log_statement', 'ddl', false)");
      const role = `logging_check_${marker.replaceAll('-', '_')}`;
      await client.query(`create role ${role} password '${marker}'`);
      await client.query(`drop role ${role}`);
    },
  },
  {
    name: 'connection',
    what: 'new session while log_connections is on: user, database, application name; no values',
    expect: { defaults: false, production: true },
    async run(client, marker, profile) {
      const server = PROFILES[profile].server;
      await setServer(client, server);
      try {
        // The marker is the new session's application name.
        const session = await connect({ connectionString: options.url, application_name: marker });
        await session.end();
      } finally {
        await setServer(client, Object.fromEntries(Object.keys(server).map((name) => [name, null])));
      }
    },
  },
];

/**
 * Changes server settings (null: back to the default) and waits until new sessions have them.
 * ALTER SYSTEM takes no parameters; the names and values are this file's own constants.
 */
async function setServer(client, settings) {
  const entries = Object.entries(settings);
  if (entries.length === 0) return;
  for (const [name, value] of entries) {
    await client.query(value === null ? `alter system reset ${name}` : `alter system set ${name} = '${value}'`);
  }
  await client.query('select pg_reload_conf()');
  for (let attempt = 1; ; attempt++) {
    const probe = await connect({ connectionString: options.url, application_name: 'cimhans-logging-check' });
    try {
      const values = await Promise.all(
        entries.map(async ([name]) => (await probe.query('select current_setting($1) as v', [name])).rows[0].v),
      );
      const reset = await Promise.all(
        entries.map(async ([name]) => (await probe.query('select boot_val from pg_settings where name = $1', [name])).rows[0].boot_val),
      );
      if (entries.every(([, value], index) => values[index] === (value ?? reset[index]))) return;
    } finally {
      await probe.end();
    }
    if (attempt >= 50) throw new Error('the server did not take the new settings');
    await new Promise((done) => setTimeout(done, 200));
  }
}

async function expectError(statement, sqlState) {
  try {
    await statement;
  } catch (error) {
    if (error.code === sqlState) return;
    // The message may hold the synthetic marker, nothing else; the code is enough.
    throw new Error(`expected SQLSTATE ${sqlState}, got ${error.code ?? 'no SQLSTATE'}`);
  }
  throw new Error(`expected SQLSTATE ${sqlState}, but the statement succeeded`);
}

/** A connected client; the server may still be starting. */
async function connect(config) {
  for (let attempt = 1; ; attempt++) {
    const client = new Client(config);
    try {
      await client.connect();
      return client;
    } catch (error) {
      if (attempt >= 30) throw error;
      await new Promise((done) => setTimeout(done, 1000));
    }
  }
}

async function run() {
  if (!options.url || !options.manifest) throw new Error('run needs --url and --manifest');
  const runId = Date.now().toString(36);
  const markers = [];
  let serverDefaults;
  for (const [profile, { settings }] of Object.entries(PROFILES)) {
    for (const testCase of CASES) {
      const marker = `synthetic-${profile}-${testCase.name}-${runId}`;
      const client = await connect({ connectionString: options.url, application_name: 'cimhans-logging-check' });
      try {
        const version = await client.query("select current_setting('server_version_num')::int as v");
        if (version.rows[0].v < 170000 || version.rows[0].v >= 180000) {
          throw new Error(`PostgreSQL 17 expected, the server is ${version.rows[0].v}`);
        }
        const superuser = await client.query("select current_setting('is_superuser') as s");
        if (superuser.rows[0].s !== 'on') throw new Error('the connection must be a superuser');
        serverDefaults ??= Object.fromEntries(
          await Promise.all(
            SETTINGS.map(async (name) => [
              name,
              (await client.query('select current_setting($1) as value', [name])).rows[0].value,
            ]),
          ),
        );
        for (const [name, value] of Object.entries(settings)) {
          await client.query('select set_config($1, $2, false)', [name, value]);
        }
        await testCase.run(client, marker, profile);
      } finally {
        await client.end();
      }
      markers.push({ profile, case: testCase.name, what: testCase.what, marker, expected: testCase.expect[profile] });
    }
  }
  writeFileSync(options.manifest, JSON.stringify({ runId, serverDefaults, profiles: PROFILES, markers }, null, 2));
  console.log(`ran ${markers.length} cases (run ${runId}); read the server log, then run "verify"`);
}

function verify() {
  if (!options.manifest || !options.log) throw new Error('verify needs --manifest and --log');
  const { serverDefaults, profiles, markers } = JSON.parse(readFileSync(options.manifest, 'utf8'));
  const log = readFileSync(options.log, 'utf8');
  console.log('server values a new session had (the "defaults" profile):');
  for (const [name, value] of Object.entries(serverDefaults)) console.log(`  ${name} = ${value}`);
  console.log('the "production" profile set:');
  for (const [name, value] of Object.entries(profiles.production.settings)) console.log(`  ${name} = ${value}`);
  const server = Object.entries(profiles.production.server).map(([name, value]) => `${name} = ${value}`);
  console.log(`  and for the server, during the connection case only: ${server.join(', ')}`);
  // The check's own errors must be in the log, or it is not this server's log.
  if (!log.includes('logging_check_unique_email_key')) {
    throw new Error("the log does not hold the check's errors: is it this server's log?");
  }
  // Evidence for the connection case (a throwaway server's synthetic names only).
  const connections = log.split('\n').filter((line) => line.includes('connection authorized'));
  console.log(`"connection authorized" lines in the log: ${connections.length}`);
  for (const line of connections.slice(-3)) console.log(`  ${line.trim()}`);
  let differences = 0;
  for (const entry of markers) {
    const found = log.includes(entry.marker);
    const same = found === entry.expected;
    if (!same) differences++;
    const expected = entry.expected ? 'in the log    ' : 'not in the log';
    console.log(
      `${same ? 'ok  ' : 'DIFF'} ${entry.profile.padEnd(10)} ${entry.case.padEnd(10)} ` +
        `expected ${expected}, ${found ? 'found    ' : 'not found'}  ${entry.what}`,
    );
  }
  if (differences > 0) {
    console.error(`${differences} case(s) differ from docs/operations/postgresql-logging.md`);
    process.exitCode = 1;
  } else {
    console.log('every case as docs/operations/postgresql-logging.md says');
  }
}

const command = positionals[0];
if (command === 'run') await run();
else if (command === 'verify') verify();
else {
  console.error('usage: check-logging.mjs run --url <superuser url> --manifest <file>');
  console.error('       check-logging.mjs verify --manifest <file> --log <server log>');
  process.exitCode = 2;
}
