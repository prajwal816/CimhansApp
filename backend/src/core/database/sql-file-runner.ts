import { createHash } from 'node:crypto';
import { readdir, readFile } from 'node:fs/promises';
import path from 'node:path';
import { type Database } from './database';

/**
 * Applies numbered SQL files (NNNN_name.sql) in order, once each.
 *
 * - Each file runs in its own transaction, under a transaction-level advisory lock, so concurrent
 *   runners (e.g. two deploys) apply each file exactly once.
 * - The history table stores a SHA-256 checksum of each applied file (BOM removed, line endings
 *   normalised to LF). If an applied file is later edited or removed, the runner stops before
 *   applying anything: applied migrations are never changed — add a new file instead.
 */
export type HistoryTable = 'schema_migrations' | 'schema_seeds';

const LOCK_KEYS: Record<HistoryTable, number> = {
  schema_migrations: 73_110_001,
  schema_seeds: 73_110_002,
};

const FILE_NAME = /^(\d{4})_[a-z0-9_]+\.sql$/;

export interface SqlFile {
  name: string;
  /** History key: namespace + name. */
  key: string;
  checksum: string;
  sql: string;
}

export interface RunSqlDirectoryOptions {
  directory: string;
  historyTable: HistoryTable;
  /** Prefix for history keys, so several seed folders can share one history table (e.g. "dev/"). */
  namespace?: string;
  /** SQL executed inside each file's transaction before the file itself (e.g. set_config calls). */
  preamble?: string;
  log?: (message: string) => void;
}

export interface RunSqlDirectoryResult {
  applied: string[];
  alreadyApplied: string[];
}

export class SqlFileRunnerError extends Error {
  override readonly name = 'SqlFileRunnerError';
}

export function normaliseSql(content: string): string {
  return content.replace(/^\uFEFF/, '').replace(/\r\n?/g, '\n');
}

export function checksumOf(sql: string): string {
  return createHash('sha256').update(sql, 'utf8').digest('hex');
}

export async function readSqlFiles(directory: string, namespace = ''): Promise<SqlFile[]> {
  const entries = await readdir(directory, { withFileTypes: true });
  const names = entries
    .filter((entry) => entry.isFile() && entry.name.endsWith('.sql'))
    .map((entry) => entry.name)
    .sort();

  const byNumber = new Map<string, string>();
  const files: SqlFile[] = [];
  for (const name of names) {
    const match = FILE_NAME.exec(name);
    if (!match?.[1]) {
      throw new SqlFileRunnerError(`Invalid SQL file name "${name}": expected NNNN_lowercase_words.sql`);
    }
    const clash = byNumber.get(match[1]);
    if (clash) {
      throw new SqlFileRunnerError(`"${clash}" and "${name}" use the same number ${match[1]}`);
    }
    byNumber.set(match[1], name);
    const sql = normaliseSql(await readFile(path.join(directory, name), 'utf8'));
    files.push({ name, key: namespace + name, checksum: checksumOf(sql), sql });
  }
  return files;
}

export async function runSqlDirectory(
  db: Database,
  options: RunSqlDirectoryOptions,
): Promise<RunSqlDirectoryResult> {
  const { historyTable, log = () => undefined } = options;
  const namespace = options.namespace ?? '';
  const lockKey = LOCK_KEYS[historyTable];
  const files = await readSqlFiles(options.directory, namespace);

  await db.transaction(async (tx) => {
    await tx.query('select pg_advisory_xact_lock($1)', [lockKey]);
    await tx.exec(
      `create table if not exists ${historyTable} (
         key         text primary key,
         checksum    text not null,
         applied_at  timestamptz not null default now()
       )`,
    );
  });

  const history = await db.query<{ key: string; checksum: string }>(
    `select key, checksum from ${historyTable} where starts_with(key, $1)`,
    [namespace],
  );
  const appliedChecksums = new Map(history.rows.map((row) => [row.key, row.checksum]));
  const filesByKey = new Map(files.map((file) => [file.key, file]));
  for (const [key, checksum] of appliedChecksums) {
    const file = filesByKey.get(key);
    if (!file) {
      throw new SqlFileRunnerError(`"${key}" was applied but is missing from ${options.directory}`);
    }
    if (file.checksum !== checksum) {
      throw new SqlFileRunnerError(
        `"${key}" was changed after it was applied. Applied files must never be edited: add a new file instead.`,
      );
    }
  }

  const result: RunSqlDirectoryResult = { applied: [], alreadyApplied: [] };
  for (const file of files) {
    if (appliedChecksums.has(file.key)) {
      result.alreadyApplied.push(file.name);
      continue;
    }
    const applied = await db.transaction(async (tx) => {
      await tx.query('select pg_advisory_xact_lock($1)', [lockKey]);
      const existing = await tx.query(`select 1 from ${historyTable} where key = $1`, [file.key]);
      if (existing.rows.length > 0) {
        return false; // applied meanwhile by a concurrent runner
      }
      if (options.preamble) {
        await tx.exec(options.preamble);
      }
      try {
        await tx.exec(file.sql);
      } catch (error) {
        const reason = error instanceof Error ? error.message : String(error);
        throw new SqlFileRunnerError(`${file.key} failed: ${reason}`, { cause: error });
      }
      await tx.query(`insert into ${historyTable} (key, checksum) values ($1, $2)`, [
        file.key,
        file.checksum,
      ]);
      return true;
    });
    if (applied) {
      log(`applied ${file.key}`);
      result.applied.push(file.name);
    } else {
      result.alreadyApplied.push(file.name);
    }
  }
  return result;
}
