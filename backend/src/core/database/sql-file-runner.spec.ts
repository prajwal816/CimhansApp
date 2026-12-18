import { mkdtemp, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { type Database, openDatabase } from './database';
import { checksumOf, normaliseSql, readSqlFiles, runSqlDirectory } from './sql-file-runner';

describe('SQL file runner', () => {
  let db: Database;
  let dir: string;

  // One database for the file (each PGlite instance holds a large WebAssembly memory until it is
  // garbage-collected); every test starts from an empty public schema.
  beforeAll(async () => {
    db = await openDatabase('pglite:memory');
  });
  afterAll(() => db?.close());

  beforeEach(async () => {
    await db.exec('drop schema public cascade; create schema public;');
    dir = await mkdtemp(path.join(tmpdir(), 'cimhans-runner-'));
  });

  afterEach(async () => {
    await rm(dir, { recursive: true, force: true });
  });

  const write = (name: string, sql: string) => writeFile(path.join(dir, name), sql, 'utf8');
  const run = () => runSqlDirectory(db, { directory: dir, historyTable: 'schema_migrations' });

  it('applies files in numeric order, once', async () => {
    await write('0002_second.sql', 'insert into log values (2);');
    await write('0001_first.sql', 'create table log (n int); insert into log values (1);');
    await write('README.md', 'ignored');

    expect(await run()).toEqual({ applied: ['0001_first.sql', '0002_second.sql'], alreadyApplied: [] });
    expect(await run()).toEqual({ applied: [], alreadyApplied: ['0001_first.sql', '0002_second.sql'] });

    const rows = await db.query<{ n: number }>('select n from log order by n');
    expect(rows.rows.map((row) => row.n)).toEqual([1, 2]);
  });

  it('refuses to continue when an applied file was edited', async () => {
    await write('0001_first.sql', 'create table log (n int);');
    await run();
    await write('0001_first.sql', 'create table log (n bigint);');
    await write('0002_second.sql', 'insert into log values (2);');

    await expect(run()).rejects.toThrow('was changed after it was applied');
    const tables = await db.query("select 1 from information_schema.tables where table_name = 'log'");
    expect(tables.rows).toHaveLength(1);
    const count = await db.query<{ n: number }>('select count(*)::int as n from log');
    expect(count.rows[0]?.n).toBe(0);
  });

  it('refuses to continue when an applied file is missing', async () => {
    await write('0001_first.sql', 'create table log (n int);');
    await run();
    await rm(path.join(dir, '0001_first.sql'));
    await expect(run()).rejects.toThrow('is missing');
  });

  it('treats CRLF and LF line endings (and a BOM) as the same file', async () => {
    await write('0001_first.sql', 'create table log (n int);\ninsert into log values (1);\n');
    await run();
    await write('0001_first.sql', '\uFEFFcreate table log (n int);\r\ninsert into log values (1);\r\n');
    await expect(run()).resolves.toEqual({ applied: [], alreadyApplied: ['0001_first.sql'] });
    expect(normaliseSql('a\r\nb\rc')).toBe('a\nb\nc');
    expect(checksumOf('x')).toMatch(/^[0-9a-f]{64}$/);
  });

  it('rolls back a failing file completely and records nothing', async () => {
    await write('0001_first.sql', 'create table log (n int);');
    await write('0002_broken.sql', 'insert into log values (1); select * from no_such_table;');

    await expect(run()).rejects.toThrow('0002_broken.sql failed');
    const count = await db.query<{ n: number }>('select count(*)::int as n from log');
    expect(count.rows[0]?.n).toBe(0);
    const history = await db.query<{ key: string }>('select key from schema_migrations order by key');
    expect(history.rows.map((row) => row.key)).toEqual(['0001_first.sql']);
  });

  it('rejects badly named files and duplicate numbers', async () => {
    await write('1_bad.sql', 'select 1;');
    await expect(readSqlFiles(dir)).rejects.toThrow('Invalid SQL file name');
    await rm(path.join(dir, '1_bad.sql'));

    await write('0001_a.sql', 'select 1;');
    await write('0001_b.sql', 'select 1;');
    await expect(readSqlFiles(dir)).rejects.toThrow('use the same number 0001');
  });

  it('keeps namespaces separate and runs the preamble inside each file transaction', async () => {
    await write(
      '0001_capture.sql',
      "create table captured as select current_setting('app.environment', true) as env;",
    );
    const result = await runSqlDirectory(db, {
      directory: dir,
      historyTable: 'schema_seeds',
      namespace: 'dev/',
      preamble: "select set_config('app.environment', 'test', true);",
    });
    expect(result.applied).toEqual(['0001_capture.sql']);

    const captured = await db.query<{ env: string }>('select env from captured');
    expect(captured.rows[0]?.env).toBe('test');
    const history = await db.query<{ key: string }>('select key from schema_seeds');
    expect(history.rows.map((row) => row.key)).toEqual(['dev/0001_capture.sql']);
  });
});
