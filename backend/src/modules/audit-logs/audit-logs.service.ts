import { Injectable } from '@nestjs/common';
import { type AuditOrigin, type AuditOutcome, AuditService } from '../../core/audit/audit.service';
import { type AccountType, type AuthenticatedUser } from '../../core/auth/authenticated-user';
import { type SqlExecutor } from '../../core/database/database';
import { parameters } from '../../core/database/sql-parameters';
import { UnitOfWork } from '../../core/database/unit-of-work';
import { AppError } from '../../core/errors/problem-details';
import { toCsv } from '../../core/http/csv';
import { decodeIdCursor, encodeIdCursor } from '../../core/http/pagination';
import {
  AUDIT_CATEGORY_DOMAINS,
  type AuditDetailDto,
  type AuditLogEntryDto,
  type AuditLogFilterDto,
  type AuditLogPageDto,
  type AuditLogQueryDto,
  categoryOf,
} from './audit-logs.dto';

/** Rows one export may hold; narrower filters are needed beyond it. */
export const EXPORT_LIMIT = 5000;
const DEFAULT_LIMIT = 50;

export const AuditLogErrors = {
  dateRange: () =>
    new AppError(422, 'validation_failed', 'Some of the information is not valid.', undefined, [
      { field: 'to', message: 'to must not be before from' },
    ]),
  exportTooLarge: () =>
    new AppError(
      422,
      'export_too_large',
      'Too many entries to export.',
      `An export holds at most ${EXPORT_LIMIT.toLocaleString('en-IN')} entries: narrow the filters.`,
    ),
};

interface AuditRow {
  id: string;
  occurred_at: Date;
  actor_user_id: string | null;
  actor_account_type: AccountType | null;
  actor_name: string | null;
  action: string;
  outcome: AuditOutcome;
  entity_type: string | null;
  entity_id: string | null;
  patient_id: string | null;
  request_id: string | null;
  ip_address: string | null;
  details: unknown;
}

// Staff names only: the people who act for the clinic. A parent appears by account type and id.
const COLUMNS = `a.id::text as id, a.occurred_at, a.actor_user_id, a.actor_account_type,
  case when a.actor_account_type in ('admin', 'therapist') then u.full_name end as actor_name,
  a.action, a.outcome, a.entity_type, a.entity_id, a.patient_id, a.request_id,
  host(a.ip_address) as ip_address, a.details`;

const DETAIL_KEY = /^[A-Za-z][A-Za-z0-9_]{0,59}$/;
const MAX_DETAIL_LENGTH = 200;

const isDetailValue = (item: unknown): item is string | number | boolean | null =>
  item === null || typeof item === 'string' || typeof item === 'number' || typeof item === 'boolean';

/**
 * The recorded details, as they are meant to be: ids, keys, states and counts (AuditEntry). Anything
 * else is left out rather than shown, so a malformed entry can never surface a payload.
 */
function detailsOf(value: unknown): AuditDetailDto[] {
  if (value === null || typeof value !== 'object' || Array.isArray(value)) {
    return [];
  }
  const details: AuditDetailDto[] = [];
  for (const [key, item] of Object.entries(value as Record<string, unknown>)) {
    if (DETAIL_KEY.test(key) && isDetailValue(item)) {
      const text = item === null ? '' : String(item);
      if (text.length <= MAX_DETAIL_LENGTH) {
        details.push({ key, value: text });
      }
    }
  }
  return details.sort((a, b) => (a.key < b.key ? -1 : a.key > b.key ? 1 : 0));
}

function toEntry(row: AuditRow): AuditLogEntryDto {
  return {
    id: row.id,
    occurredAt: row.occurred_at,
    actor:
      row.actor_user_id && row.actor_account_type
        ? { userId: row.actor_user_id, accountType: row.actor_account_type, name: row.actor_name }
        : null,
    action: row.action,
    category: categoryOf(row.action),
    outcome: row.outcome,
    entityType: row.entity_type,
    entityId: row.entity_id,
    patientId: row.patient_id,
    requestId: row.request_id,
    ipAddress: row.ip_address,
    details: detailsOf(row.details),
  };
}

/** The filters as SQL conditions on audit_logs a; values are parameters. */
function conditions(filter: AuditLogFilterDto, p: (value: unknown) => string): string[] {
  if (filter.from !== undefined && filter.to !== undefined && filter.to < filter.from) {
    throw AuditLogErrors.dateRange();
  }
  const where: string[] = [];
  if (filter.actorUserId !== undefined) {
    where.push(`a.actor_user_id = ${p(filter.actorUserId)}`);
  }
  if (filter.patientId !== undefined) {
    where.push(`a.patient_id = ${p(filter.patientId)}`);
  }
  if (filter.action !== undefined) {
    where.push(`a.action = ${p(filter.action)}`);
  }
  if (filter.category !== undefined) {
    where.push(
      `split_part(a.action, '.', 1) = any(${p([...AUDIT_CATEGORY_DOMAINS[filter.category]])}::text[])`,
    );
  }
  if (filter.outcome !== undefined) {
    where.push(`a.outcome = ${p(filter.outcome)}`);
  }
  // Clinic dates: a day runs from midnight to midnight in Asia/Kolkata.
  if (filter.from !== undefined) {
    where.push(`a.occurred_at >= (${p(filter.from)}::date::timestamp at time zone 'Asia/Kolkata')`);
  }
  if (filter.to !== undefined) {
    where.push(`a.occurred_at < ((${p(filter.to)}::date + 1)::timestamp at time zone 'Asia/Kolkata')`);
  }
  return where;
}

/** What a search or export was for: the filters used, never the entries it returned. */
function searchDetails(filter: AuditLogFilterDto): Record<string, string> {
  const used: Record<string, string> = {};
  for (const key of ['actorUserId', 'action', 'category', 'outcome', 'from', 'to'] as const) {
    if (filter[key] !== undefined) {
      used[key] = filter[key];
    }
  }
  const names = [...Object.keys(used), ...(filter.patientId !== undefined ? ['patientId'] : [])].sort();
  return { filters: names.join(','), ...used };
}

const CLINIC_TIME = new Intl.DateTimeFormat('en-CA', {
  timeZone: 'Asia/Kolkata',
  year: 'numeric',
  month: '2-digit',
  day: '2-digit',
  hour: '2-digit',
  minute: '2-digit',
  second: '2-digit',
  hourCycle: 'h23',
});

/** 2026-12-24T10:15:00+05:30: clinic time with its offset, unambiguous in a spreadsheet. */
function clinicTimestamp(instant: Date): string {
  const part = Object.fromEntries(
    CLINIC_TIME.formatToParts(instant).map((piece) => [piece.type, piece.value]),
  );
  return `${part.year}-${part.month}-${part.day}T${part.hour}:${part.minute}:${part.second}+05:30`;
}

export const EXPORT_COLUMNS = [
  'id',
  'occurred_at',
  'actor_user_id',
  'actor_account_type',
  'actor_name',
  'action',
  'category',
  'outcome',
  'entity_type',
  'entity_id',
  'patient_id',
  'request_id',
  'details',
] as const;

/**
 * The audit log viewer (ADM-14, audit.view). Every search and every export is itself recorded,
 * in the same transaction and after the read, so a search never lists its own entry and nothing
 * is shown if the record cannot be written. Viewing entries writes no further entries: no
 * recursion. Exports leave out IP addresses and keep to the columns above.
 */
@Injectable()
export class AuditLogsService {
  constructor(
    private readonly unitOfWork: UnitOfWork,
    private readonly audit: AuditService,
  ) {}

  async search(
    actor: AuthenticatedUser,
    origin: AuditOrigin,
    query: AuditLogQueryDto,
  ): Promise<AuditLogPageDto> {
    const cursor = decodeIdCursor(query.cursor);
    const limit = query.limit ?? DEFAULT_LIMIT;
    const { values, p } = parameters();
    const where = conditions(query, p);
    if (cursor !== null) {
      where.push(`a.id < ${p(cursor)}::bigint`);
    }
    return this.unitOfWork.run(actor.id, async (tx) => {
      const rows = await this.rows(tx, where, values, `${p(limit + 1)}::int`);
      const page = rows.slice(0, limit);
      await this.audit.record(tx, origin, {
        action: 'audit.search',
        outcome: 'success',
        entityType: 'audit_log',
        patientId: query.patientId,
        details: { ...searchDetails(query), nextPage: cursor !== null, results: page.length },
      });
      return {
        items: page.map(toEntry),
        nextCursor: rows.length > limit ? encodeIdCursor(page[page.length - 1]!.id) : null,
      };
    });
  }

  /** The matching entries as CSV, newest first; refused beyond EXPORT_LIMIT rows. */
  async export(actor: AuthenticatedUser, origin: AuditOrigin, filter: AuditLogFilterDto): Promise<string> {
    const { values, p } = parameters();
    const where = conditions(filter, p);
    return this.unitOfWork.run(actor.id, async (tx) => {
      const rows = await this.rows(tx, where, values, `${p(EXPORT_LIMIT + 1)}::int`);
      if (rows.length > EXPORT_LIMIT) {
        throw AuditLogErrors.exportTooLarge();
      }
      await this.audit.record(tx, origin, {
        action: 'audit.export',
        outcome: 'success',
        entityType: 'audit_log',
        patientId: filter.patientId,
        details: { ...searchDetails(filter), rows: rows.length },
      });
      return toCsv(
        EXPORT_COLUMNS,
        rows.map((row) => [
          row.id,
          clinicTimestamp(row.occurred_at),
          row.actor_user_id,
          row.actor_account_type,
          row.actor_name,
          row.action,
          categoryOf(row.action),
          row.outcome,
          row.entity_type,
          row.entity_id,
          row.patient_id,
          row.request_id,
          detailsOf(row.details)
            .map((detail) => `${detail.key}=${detail.value}`)
            .join('; '),
        ]),
      );
    });
  }

  private async rows(
    tx: SqlExecutor,
    where: string[],
    values: unknown[],
    limit: string,
  ): Promise<AuditRow[]> {
    const { rows } = await tx.query<AuditRow>(
      `select ${COLUMNS}
         from audit_logs a left join users u on u.id = a.actor_user_id
        ${where.length ? `where ${where.join(' and ')}` : ''}
        order by a.id desc
        limit ${limit}`,
      values,
    );
    return rows;
  }
}
