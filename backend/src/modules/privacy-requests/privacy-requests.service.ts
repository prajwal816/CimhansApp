import { Inject, Injectable } from '@nestjs/common';
import { type InferResult, sql } from 'kysely';
import { type AuthenticatedUser } from '../../core/auth/authenticated-user';
import { PatientAccessService } from '../../core/auth/patient-access.service';
import { type AuditOrigin, AuditService } from '../../core/audit/audit.service';
import { DATABASE, type Database } from '../../core/database/database';
import { all, first, qb } from '../../core/database/query';
import { integerSetting } from '../../core/database/settings';
import { UnitOfWork } from '../../core/database/unit-of-work';
import {
  afterCursor,
  cursorInstant,
  DEFAULT_PAGE_SIZE,
  decodeCursor,
  pageOf,
  type PageQueryDto,
} from '../../core/http/pagination';
import {
  type CreatePrivacyRequestDto,
  type PrivacyRequestDto,
  type PrivacyRequestKind,
  type PrivacyRequestPageDto,
  type PrivacyRequestStatus,
} from './privacy-requests.dto';

const COLUMNS = ['id', 'kind', 'status', 'details', 'patient_id', 'created_at', 'closed_at'] as const;

function ownRequests(userId: string) {
  return qb
    .selectFrom('privacy_requests')
    .select([...COLUMNS, cursorInstant('created_at').as('cursor_at')])
    .where('user_id', '=', userId);
}

type Row = Omit<InferResult<ReturnType<typeof ownRequests>>[number], 'cursor_at'>;

const toDto = (row: Row): PrivacyRequestDto => ({
  id: row.id,
  kind: row.kind as PrivacyRequestKind,
  status: row.status as PrivacyRequestStatus,
  details: row.details,
  patientId: row.patient_id,
  createdAt: row.created_at,
  closedAt: row.closed_at,
});

/**
 * Privacy requests about the user's own data or a child's (AUTH-13). M02 records them; the
 * clinic handles them from M07. The due date comes from privacy.request_response_days, an
 * internal target until the clinic's legal advice sets it (D10).
 */
@Injectable()
export class PrivacyRequestsService {
  constructor(
    @Inject(DATABASE) private readonly db: Database,
    private readonly unitOfWork: UnitOfWork,
    private readonly audit: AuditService,
    private readonly patientAccess: PatientAccessService,
  ) {}

  async submit(
    user: AuthenticatedUser,
    origin: AuditOrigin,
    body: CreatePrivacyRequestDto,
  ): Promise<PrivacyRequestDto> {
    const patientId = body.patientId ?? null;
    if (patientId !== null) {
      await this.patientAccess.requireGuardian(user, origin, patientId, 'privacy_request.submit');
    }
    return this.unitOfWork.run(user.id, async (tx) => {
      const days = await integerSetting(tx, 'privacy.request_response_days');
      const row = await first(
        tx,
        qb
          .insertInto('privacy_requests')
          .values({
            user_id: user.id,
            patient_id: patientId,
            kind: body.kind,
            details: body.details ? body.details : null,
            due_at: sql<Date>`now() + make_interval(days => ${days})`,
          })
          .returning(COLUMNS),
      );
      if (!row) {
        throw new Error('the privacy_requests insert returned no row');
      }
      await this.audit.record(tx, origin, {
        action: 'privacy_request.submit',
        outcome: 'success',
        entityType: 'privacy_request',
        entityId: row.id,
        ...(patientId !== null ? { patientId } : {}),
        details: { kind: body.kind },
      });
      return toDto(row);
    });
  }

  async listOwn(user: AuthenticatedUser, query: PageQueryDto): Promise<PrivacyRequestPageDto> {
    const limit = query.limit ?? DEFAULT_PAGE_SIZE;
    const rows = await all(
      this.db,
      ownRequests(user.id)
        .where(afterCursor('created_at', 'id', decodeCursor(query.cursor)))
        .orderBy('created_at', 'desc')
        .orderBy('id', 'desc')
        .limit(limit + 1),
    );
    const page = pageOf(rows, limit);
    return { items: page.rows.map(toDto), nextCursor: page.nextCursor };
  }
}
