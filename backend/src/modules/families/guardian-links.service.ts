import { Inject, Injectable } from '@nestjs/common';
import { type AuthenticatedUser } from '../../core/auth/authenticated-user';
import { type AuditOrigin, AuditService } from '../../core/audit/audit.service';
import { DATABASE, type Database, type SqlExecutor } from '../../core/database/database';
import { likeTerm, parameters } from '../../core/database/sql-parameters';
import { UnitOfWork } from '../../core/database/unit-of-work';
import { AppError } from '../../core/errors/problem-details';
import { staleVersion } from '../../core/http/if-match';
import { decodeCursor, DEFAULT_PAGE_SIZE, pageOf } from '../../core/http/pagination';
import { type UserStatus } from '../permissions/roles.dto';
import {
  type GuardianLinkDetailDto,
  type GuardianLinkListQueryDto,
  type GuardianLinkPageDto,
  type GuardianLinkStatus,
  type PatientStatus,
  type UpdateGuardianLinkDto,
  type VerifyGuardianLinkDto,
} from './families.dto';
import {
  GUARDIAN_LINK_COLUMNS,
  GUARDIAN_LINK_FROM,
  guardianLink,
  type GuardianLinkRow,
  toGuardianLink,
} from './family-queries';

export const GuardianLinkErrors = {
  notFound: () => new AppError(404, 'not_found', 'The requested resource was not found.'),
  noChange: () =>
    new AppError(422, 'validation_failed', 'Some of the information is not valid.', undefined, [
      { field: 'body', message: 'name at least one field to change' },
    ]),
  invalidChange: () =>
    new AppError(
      409,
      'invalid_status_change',
      'This change is not allowed in the record\u2019s current state.',
    ),
  parentDeactivated: () => new AppError(409, 'account_deactivated', 'This account is deactivated.'),
  primaryTaken: () =>
    new AppError(
      409,
      'conflict',
      'Another verified guardian is already the primary guardian of this patient.',
    ),
  validUntil: () =>
    new AppError(422, 'validation_failed', 'Some of the information is not valid.', undefined, [
      { field: 'validUntil', message: 'validUntil must not be before today' },
    ]),
};

interface LockedLink {
  id: string;
  patient_id: string;
  status: GuardianLinkStatus;
  version: number;
  is_primary: boolean;
  patient_status: PatientStatus;
  parent_status: UserStatus;
}

/**
 * Guardian verification (ADM-03, PRD §7.5): pending → verified | rejected, verified → revoked.
 * Rejected and revoked links stay as they are; a new link would be a new request. The four
 * capabilities are separate flags. Revocation takes effect on the parent's next request, because
 * every patient-scoped request checks is_verified_guardian.
 */
@Injectable()
export class GuardianLinksService {
  constructor(
    @Inject(DATABASE) private readonly db: Database,
    private readonly unitOfWork: UnitOfWork,
    private readonly audit: AuditService,
  ) {}

  /** Oldest first, so the verification queue is worked in the order requests arrived. */
  async list(query: GuardianLinkListQueryDto): Promise<GuardianLinkPageDto> {
    const limit = query.limit ?? DEFAULT_PAGE_SIZE;
    const cursor = decodeCursor(query.cursor);
    const { values, p } = parameters();
    const where: string[] = [];
    if (query.status) {
      where.push(`gr.verification_status = ${p(query.status)}`);
    }
    if (query.patientId) {
      where.push(`gr.patient_id = ${p(query.patientId)}`);
    }
    if (query.q) {
      const term = p(likeTerm(query.q));
      where.push(`(concat_ws(' ', p.first_name, p.last_name) ilike '%' || ${term} || '%'
                   or u.full_name ilike '%' || ${term} || '%'
                   or u.email ilike '%' || ${term} || '%')`);
    }
    if (cursor) {
      where.push(`(gr.created_at, gr.id) > (${p(cursor.at)}::timestamptz, ${p(cursor.id)}::uuid)`);
    }
    const { rows } = await this.db.query<GuardianLinkRow>(
      `select ${GUARDIAN_LINK_COLUMNS} ${GUARDIAN_LINK_FROM}
        ${where.length > 0 ? `where ${where.join(' and ')}` : ''}
        order by gr.created_at, gr.id
        limit ${p(limit + 1)}`,
      values,
    );
    const page = pageOf(rows, limit);
    return { items: page.rows.map(toGuardianLink), nextCursor: page.nextCursor };
  }

  async get(id: string): Promise<GuardianLinkDetailDto> {
    const link = await guardianLink(this.db, id);
    if (!link) {
      throw GuardianLinkErrors.notFound();
    }
    return { ...link, history: await this.history(this.db, id) };
  }

  async verify(
    actor: AuthenticatedUser,
    origin: AuditOrigin,
    id: string,
    body: VerifyGuardianLinkDto,
  ): Promise<GuardianLinkDetailDto> {
    return this.unitOfWork.run(actor.id, async (tx) => {
      const link = await this.lock(tx, id);
      if (link.status !== 'pending' || link.patient_status === 'archived') {
        throw GuardianLinkErrors.invalidChange();
      }
      if (link.parent_status === 'deactivated') {
        throw GuardianLinkErrors.parentDeactivated();
      }
      const isPrimary = body.isPrimary ?? link.is_primary;
      if (isPrimary) {
        await this.checkPrimaryFree(tx, link);
      }
      if (body.validUntil !== undefined) {
        await checkValidUntil(tx, body.validUntil);
      }
      await tx.query(
        `update guardian_relationships
            set verification_status = 'verified', verification_method = $2, verification_note = $3,
                verified_by = $4, verified_at = now(), is_primary = $5,
                can_book = coalesce($6, can_book),
                can_view_clinical_reports = coalesce($7, can_view_clinical_reports),
                can_message = coalesce($8, can_message),
                can_manage_billing = coalesce($9, can_manage_billing),
                valid_until = coalesce($10::date, valid_until)
          where id = $1`,
        [
          id,
          body.method,
          body.note,
          actor.id,
          isPrimary,
          body.canBook ?? null,
          body.canViewClinicalReports ?? null,
          body.canMessage ?? null,
          body.canManageBilling ?? null,
          body.validUntil ?? null,
        ],
      );
      await this.record(tx, origin, link, 'verify', { method: body.method, isPrimary });
      return this.detail(tx, id);
    });
  }

  async reject(
    actor: AuthenticatedUser,
    origin: AuditOrigin,
    id: string,
    reason: string,
  ): Promise<GuardianLinkDetailDto> {
    return this.unitOfWork.run(actor.id, async (tx) => {
      const link = await this.lock(tx, id);
      if (link.status !== 'pending') {
        throw GuardianLinkErrors.invalidChange();
      }
      await tx.query(
        `update guardian_relationships set verification_status = 'rejected', rejected_reason = $2 where id = $1`,
        [id, reason],
      );
      await this.record(tx, origin, link, 'reject');
      return this.detail(tx, id);
    });
  }

  async revoke(
    actor: AuthenticatedUser,
    origin: AuditOrigin,
    id: string,
    reason: string,
  ): Promise<GuardianLinkDetailDto> {
    return this.unitOfWork.run(actor.id, async (tx) => {
      const link = await this.lock(tx, id);
      if (link.status !== 'verified') {
        throw GuardianLinkErrors.invalidChange();
      }
      await tx.query(
        `update guardian_relationships
            set verification_status = 'revoked', revoked_by = $2, revoked_at = now(), revoked_reason = $3
          where id = $1`,
        [id, actor.id, reason],
      );
      await this.record(tx, origin, link, 'revoke');
      return this.detail(tx, id);
    });
  }

  async update(
    actor: AuthenticatedUser,
    origin: AuditOrigin,
    id: string,
    version: number,
    body: UpdateGuardianLinkDto,
  ): Promise<GuardianLinkDetailDto> {
    const changed = Object.keys(body).filter((key) => body[key as keyof UpdateGuardianLinkDto] !== undefined);
    if (changed.length === 0) {
      throw GuardianLinkErrors.noChange();
    }
    return this.unitOfWork.run(actor.id, async (tx) => {
      const link = await this.lock(tx, id);
      if (link.version !== version) {
        throw staleVersion();
      }
      if (link.status !== 'pending' && link.status !== 'verified') {
        throw GuardianLinkErrors.invalidChange();
      }
      if (body.isPrimary === true && link.status === 'verified' && !link.is_primary) {
        await this.checkPrimaryFree(tx, link);
      }
      if (body.validUntil !== undefined && body.validUntil !== null) {
        await checkValidUntil(tx, body.validUntil);
      }
      const columns: Record<string, unknown> = {};
      const set = (column: string, value: unknown) => {
        if (value !== undefined) {
          columns[column] = value;
        }
      };
      set('relationship', body.relationship);
      set('relationship_note', body.relationshipNote);
      set('is_primary', body.isPrimary);
      set('can_book', body.canBook);
      set('can_view_clinical_reports', body.canViewClinicalReports);
      set('can_message', body.canMessage);
      set('can_manage_billing', body.canManageBilling);
      set('valid_until', body.validUntil);
      const { values, p } = parameters();
      const assignments = Object.entries(columns).map(([column, value]) => `${column} = ${p(value)}`);
      await tx.query(
        `update guardian_relationships set ${assignments.join(', ')} where id = ${p(id)}`,
        values,
      );
      await this.record(tx, origin, link, 'update', { fields: changed.sort().join(',') });
      return this.detail(tx, id);
    });
  }

  private async lock(tx: SqlExecutor, id: string): Promise<LockedLink> {
    const { rows } = await tx.query<LockedLink>(
      `select gr.id, gr.patient_id, gr.verification_status as status, gr.version, gr.is_primary,
              p.status as patient_status, u.status as parent_status
         from guardian_relationships gr
         join patient_profiles p on p.id = gr.patient_id
         join parent_profiles pp on pp.id = gr.parent_profile_id
         join users u on u.id = pp.user_id
        where gr.id = $1
          for update of gr`,
      [id],
    );
    if (!rows[0]) {
      throw GuardianLinkErrors.notFound();
    }
    return rows[0];
  }

  /** One verified primary guardian per patient; the database refuses a second one as well. */
  private async checkPrimaryFree(tx: SqlExecutor, link: LockedLink): Promise<void> {
    const { rows } = await tx.query<{ found: boolean }>(
      `select exists (select 1 from guardian_relationships
                       where patient_id = $1 and id <> $2 and is_primary and verification_status = 'verified') as found`,
      [link.patient_id, link.id],
    );
    if (rows[0]?.found === true) {
      throw GuardianLinkErrors.primaryTaken();
    }
  }

  private async record(
    tx: SqlExecutor,
    origin: AuditOrigin,
    link: LockedLink,
    verb: 'verify' | 'reject' | 'revoke' | 'update',
    details?: Record<string, string | boolean>,
  ): Promise<void> {
    await this.audit.record(tx, origin, {
      action: `guardian_link.${verb}`,
      outcome: 'success',
      entityType: 'guardian_link',
      entityId: link.id,
      patientId: link.patient_id,
      details: { from: link.status, ...details },
    });
  }

  private async detail(executor: SqlExecutor, id: string): Promise<GuardianLinkDetailDto> {
    const link = (await guardianLink(executor, id))!;
    return { ...link, history: await this.history(executor, id) };
  }

  /** The link's recorded events: registration or creation, then each decision and change. */
  private async history(executor: SqlExecutor, id: string) {
    const { rows } = await executor.query<{ action: string; occurred_at: Date; actor_name: string | null }>(
      `select a.action, a.occurred_at, u.full_name as actor_name
         from audit_logs a left join users u on u.id = a.actor_user_id
        where a.entity_type = 'guardian_link' and a.entity_id = $1 and a.outcome = 'success'
        order by a.id`,
      [id],
    );
    return rows.map((row) => ({
      action: row.action,
      occurredAt: row.occurred_at,
      actorName: row.actor_name,
    }));
  }
}

async function checkValidUntil(tx: SqlExecutor, validUntil: string): Promise<void> {
  const { rows } = await tx.query<{ past: boolean }>('select $1::date < clinic_today() as past', [
    validUntil,
  ]);
  if (rows[0]?.past === true) {
    throw GuardianLinkErrors.validUntil();
  }
}
