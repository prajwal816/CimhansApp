import { Inject, Injectable } from '@nestjs/common';
import { type AccountType, type RequestContext } from '../auth/authenticated-user';
import { DATABASE, type Database, type SqlExecutor } from '../database/database';
import { execute, qb } from '../database/query';

export type AuditOutcome = 'success' | 'denied' | 'error';

/** Who acted, and from where. Actor fields are null for system actions and anonymous requests. */
export interface AuditOrigin {
  readonly actorUserId: string | null;
  readonly actorAccountType: AccountType | null;
  readonly requestId: string | null;
  readonly ipAddress: string | null;
}

export const SYSTEM_ORIGIN: AuditOrigin = Object.freeze({
  actorUserId: null,
  actorAccountType: null,
  requestId: null,
  ipAddress: null,
});

/**
 * One audit entry. details holds ids, keys and counts only: never names, contact details,
 * clinical text, tokens or passwords (03-database-schema.md, audit_logs).
 */
export interface AuditEntry {
  /** domain.verb, e.g. invitation.create, patient.read */
  readonly action: string;
  readonly outcome: AuditOutcome;
  readonly entityType?: string;
  readonly entityId?: string;
  readonly patientId?: string;
  readonly details?: Readonly<Record<string, string | number | boolean | null>>;
}

const ACTION = /^[a-z_]+\.[a-z_]+$/;
const IPV4_MAPPED = /^::ffff:(\d{1,3}(\.\d{1,3}){3})$/i;

export function auditOriginOf(request: RequestContext): AuditOrigin {
  const ip = request.ip?.replace(IPV4_MAPPED, '$1');
  return {
    actorUserId: request.user?.id ?? null,
    actorAccountType: request.user?.accountType ?? null,
    requestId: request.requestId ?? null,
    ipAddress: ip && ip.length > 0 ? ip : null,
  };
}

/**
 * Writes audit_logs (append-only): every write, every read of restricted clinical data and
 * every denied patient-scoped request (02-architecture.md §4.2).
 */
@Injectable()
export class AuditService {
  constructor(@Inject(DATABASE) private readonly db: Database) {}

  /** Inside the transaction of the change it describes: the entry commits or rolls back with it. */
  async record(tx: SqlExecutor, origin: AuditOrigin, entry: AuditEntry): Promise<void> {
    if (!ACTION.test(entry.action)) {
      throw new Error(`audit action must look like domain.verb (got ${entry.action})`);
    }
    await execute(
      tx,
      qb.insertInto('audit_logs').values({
        actor_user_id: origin.actorUserId,
        actor_account_type: origin.actorAccountType,
        action: entry.action,
        outcome: entry.outcome,
        entity_type: entry.entityType ?? null,
        entity_id: entry.entityId ?? null,
        patient_id: entry.patientId ?? null,
        request_id: origin.requestId,
        ip_address: origin.ipAddress,
        details: JSON.stringify(entry.details ?? {}),
      }),
    );
  }

  /**
   * A refused request: written in its own transaction, because the request itself fails and
   * whatever it started is rolled back.
   */
  async recordDenied(origin: AuditOrigin, entry: Omit<AuditEntry, 'outcome'>): Promise<void> {
    await this.db.transaction((tx) => this.record(tx, origin, { ...entry, outcome: 'denied' }));
  }
}
