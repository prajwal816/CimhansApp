import { ApiPropertyOptional } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import { IsInt, IsOptional, IsString, Max, MaxLength, Min } from 'class-validator';
import { type RawBuilder, sql } from 'kysely';
import { AppError } from '../errors/problem-details';

/** ?limit= (1–100, default 20) and ?cursor= (04-api-spec.md §3). */
export class PageQueryDto {
  @ApiPropertyOptional({ minimum: 1, maximum: 100, default: 20 })
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(100)
  readonly limit?: number;

  @ApiPropertyOptional({ description: 'nextCursor of the previous page' })
  @IsOptional()
  @IsString()
  @MaxLength(200)
  readonly cursor?: string;
}

export const DEFAULT_PAGE_SIZE = 20;

/**
 * Position after the last item of a page, for lists ordered by (created_at, id) newest first.
 * at keeps the microseconds of created_at: a JavaScript Date has milliseconds only, and rows
 * created within the same millisecond would otherwise be skipped.
 */
export interface PageCursor {
  readonly at: string;
  readonly id: string;
}

const INSTANT = /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{6}Z$/;
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;

/** A timestamptz column as UTC text with microseconds, selected as the row's cursor_at. */
export function cursorInstant(column: string): RawBuilder<string> {
  return sql<string>`to_char(${sql.ref(column)} at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"')`;
}

/** Rows after the cursor in (created_at, id) descending order; true when there is no cursor. */
export function afterCursor(createdAt: string, id: string, cursor: PageCursor | null): RawBuilder<boolean> {
  return cursor
    ? sql<boolean>`(${sql.ref(createdAt)}, ${sql.ref(id)}) < (${cursor.at}::timestamptz, ${cursor.id}::uuid)`
    : sql<boolean>`true`;
}

export function encodeCursor(cursor: PageCursor): string {
  return Buffer.from(JSON.stringify([cursor.at, cursor.id])).toString('base64url');
}

/** Reads a cursor this API issued; anything else is answered 400. */
export function decodeCursor(value: string | undefined): PageCursor | null {
  if (value === undefined) {
    return null;
  }
  try {
    const parsed: unknown = JSON.parse(Buffer.from(value, 'base64url').toString('utf8'));
    if (Array.isArray(parsed) && parsed.length === 2) {
      const [at, id] = parsed as unknown[];
      if (typeof at === 'string' && INSTANT.test(at) && typeof id === 'string' && UUID.test(id)) {
        return { at, id };
      }
    }
  } catch {
    // fall through
  }
  throw new AppError(400, 'bad_request', 'The page cursor is not valid.');
}

/** Splits limit + 1 fetched rows into a page and the cursor of the next one. */
export function pageOf<Row extends { cursor_at: string; id: string }>(
  rows: readonly Row[],
  limit: number,
): { rows: Row[]; nextCursor: string | null } {
  const page = rows.slice(0, limit);
  const last = page.at(-1);
  return {
    rows: page,
    nextCursor: rows.length > limit && last ? encodeCursor({ at: last.cursor_at, id: last.id }) : null,
  };
}

/** Position after the last item of a list ordered by a text key (such as a name), then id. */
export interface KeyCursor {
  readonly key: string;
  readonly id: string;
}

const MAX_CURSOR_KEY = 300;

export function encodeKeyCursor(cursor: KeyCursor): string {
  return Buffer.from(JSON.stringify(['k', cursor.key, cursor.id])).toString('base64url');
}

/** Reads a key cursor this API issued; anything else is answered 400. */
export function decodeKeyCursor(value: string | undefined): KeyCursor | null {
  if (value === undefined) {
    return null;
  }
  try {
    const parsed: unknown = JSON.parse(Buffer.from(value, 'base64url').toString('utf8'));
    if (Array.isArray(parsed) && parsed.length === 3 && parsed[0] === 'k') {
      const [, key, id] = parsed as unknown[];
      if (
        typeof key === 'string' &&
        key.length <= MAX_CURSOR_KEY &&
        typeof id === 'string' &&
        UUID.test(id)
      ) {
        return { key, id };
      }
    }
  } catch {
    // fall through
  }
  throw new AppError(400, 'bad_request', 'The page cursor is not valid.');
}

/** Rows after the cursor in (sortKey, id) ascending order; true when there is no cursor. */
export function afterKeyCursor(
  sortKey: RawBuilder<string>,
  id: string,
  cursor: KeyCursor | null,
): RawBuilder<boolean> {
  return cursor
    ? sql<boolean>`(${sortKey}, ${sql.ref(id)}) > (${cursor.key}, ${cursor.id}::uuid)`
    : sql<boolean>`true`;
}

/** Splits limit + 1 rows ordered by (sort_key, id) into a page and the cursor of the next one. */
export function keyPageOf<Row extends { sort_key: string; id: string }>(
  rows: readonly Row[],
  limit: number,
): { rows: Row[]; nextCursor: string | null } {
  const page = rows.slice(0, limit);
  const last = page.at(-1);
  return {
    rows: page,
    nextCursor: rows.length > limit && last ? encodeKeyCursor({ key: last.sort_key, id: last.id }) : null,
  };
}

const SERIAL_ID = /^[1-9][0-9]{0,18}$/;

/** A cursor for lists ordered by a bigint id, newest first (the audit log). */
export function encodeIdCursor(id: string): string {
  return Buffer.from(JSON.stringify(['i', id])).toString('base64url');
}

export function decodeIdCursor(value: string | undefined): string | null {
  if (value === undefined) {
    return null;
  }
  try {
    const parsed: unknown = JSON.parse(Buffer.from(value, 'base64url').toString('utf8'));
    if (Array.isArray(parsed) && parsed.length === 2 && parsed[0] === 'i') {
      const id: unknown = parsed[1];
      if (typeof id === 'string' && SERIAL_ID.test(id)) {
        return id;
      }
    }
  } catch {
    // fall through
  }
  throw new AppError(400, 'bad_request', 'The page cursor is not valid.');
}
