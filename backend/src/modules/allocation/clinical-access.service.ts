import { Inject, Injectable } from '@nestjs/common';
import { type AuthenticatedUser } from '../../core/auth/authenticated-user';
import { type AuditOrigin, AuditService } from '../../core/audit/audit.service';
import { DATABASE, type Database, type SqlExecutor } from '../../core/database/database';
import { likeTerm, parameters } from '../../core/database/sql-parameters';
import { UnitOfWork } from '../../core/database/unit-of-work';
import { AppError } from '../../core/errors/problem-details';
import { decodeKeyCursor, DEFAULT_PAGE_SIZE, keyPageOf } from '../../core/http/pagination';
import { type ClinicalAccessState } from '../dashboards/therapist-dashboard.dto';
import { type EmploymentStatus } from '../employees/employees.dto';
import { type UserStatus } from '../permissions/roles.dto';
import {
  type ApprovalMethod,
  type ClinicalAccessEntryDto,
  type ClinicalAccessPageDto,
  type ClinicalAccessQueryDto,
} from './allocation.dto';

export const ClinicalAccessErrors = {
  notFound: () => new AppError(404, 'not_found', 'The requested resource was not found.'),
  notDirector: () =>
    new AppError(
      403,
      'approval_required',
      'Only an active clinical director approves or revokes clinical access.',
    ),
  ownAccess: () =>
    new AppError(
      403,
      'approval_required',
      'Your own clinical access must be changed by another clinical director.',
    ),
  invalidChange: () =>
    new AppError(
      409,
      'invalid_status_change',
      'This change is not allowed in the record\u2019s current state.',
    ),
  employeeInactive: () => new AppError(409, 'employee_inactive', 'This employee is no longer active.'),
  accountDeactivated: () => new AppError(409, 'account_deactivated', 'This account is deactivated.'),
};

const STATE = `case when tp.clinical_access_revoked_at is not null then 'revoked'
                    when tp.clinical_access_approved_at is not null then 'approved'
                    else 'pending' end`;

const COLUMNS = `
  tp.id, ep.id as employee_id, ep.full_name, ep.designation, ep.employment_status, ep.user_id, u.status as account_status,
  ${STATE} as state, tp.clinical_access_approval_method, tp.clinical_access_approved_at, au.full_name as approved_by_name,
  tp.clinical_access_revoked_at,
  coalesce((select array_agg(distinct r.key order by r.key) from user_roles ur
    join roles r on r.id = ur.role_id where ur.user_id = ep.user_id), '{}') as roles,
  (select count(*)::int from therapist_assignments ta
    where ta.therapist_profile_id = tp.id and ta.status = 'active') as active_assignments,
  lower(ep.full_name) as sort_key`;

const FROM = `
  from therapist_profiles tp
  join employee_profiles ep on ep.id = tp.employee_profile_id
  left join users u on u.id = ep.user_id
  left join users au on au.id = tp.clinical_access_approved_by`;

interface EntryRow {
  id: string;
  employee_id: string;
  full_name: string;
  designation: string;
  employment_status: EmploymentStatus;
  user_id: string | null;
  account_status: UserStatus | null;
  state: ClinicalAccessState;
  clinical_access_approval_method: ApprovalMethod | null;
  clinical_access_approved_at: Date | null;
  approved_by_name: string | null;
  clinical_access_revoked_at: Date | null;
  roles: string[];
  active_assignments: number;
  sort_key: string;
}

const toEntry = (row: EntryRow, actorId: string): ClinicalAccessEntryDto => ({
  therapistProfileId: row.id,
  employeeId: row.employee_id,
  fullName: row.full_name,
  designation: row.designation,
  employmentStatus: row.employment_status,
  account:
    row.user_id && row.account_status
      ? { userId: row.user_id, status: row.account_status, roles: row.roles }
      : null,
  state: row.state,
  approvalMethod: row.clinical_access_approval_method,
  approvedAt: row.clinical_access_approved_at,
  approvedBy: row.approved_by_name,
  revokedAt: row.clinical_access_revoked_at,
  activeAssignments: row.active_assignments,
  isSelf: row.user_id === actorId,
});

/**
 * Clinical access (05-permissions.md §1): approved or revoked only by an active clinical
 * director, never for themselves (the database refuses both as well, CH005). Employee management
 * cannot change it. A revocation applies on the therapist's next request, because every
 * patient-scoped check requires approved access; assignments stay for the clinic to reassign.
 */
@Injectable()
export class ClinicalAccessService {
  constructor(
    @Inject(DATABASE) private readonly db: Database,
    private readonly unitOfWork: UnitOfWork,
    private readonly audit: AuditService,
  ) {}

  async list(actor: AuthenticatedUser, query: ClinicalAccessQueryDto): Promise<ClinicalAccessPageDto> {
    await this.requireDirector(this.db, actor);
    const limit = query.limit ?? DEFAULT_PAGE_SIZE;
    const cursor = decodeKeyCursor(query.cursor);
    const { values, p } = parameters();
    const where: string[] = [];
    if (query.q) {
      where.push(`ep.full_name ilike '%' || ${p(likeTerm(query.q))} || '%'`);
    }
    if (query.state) {
      where.push(`${STATE} = ${p(query.state)}`);
    }
    if (cursor) {
      where.push(`(lower(ep.full_name), tp.id) > (${p(cursor.key)}, ${p(cursor.id)}::uuid)`);
    }
    const { rows } = await this.db.query<EntryRow>(
      `select ${COLUMNS} ${FROM}
        ${where.length > 0 ? `where ${where.join(' and ')}` : ''}
        order by lower(ep.full_name), tp.id
        limit ${p(limit + 1)}`,
      values,
    );
    const page = keyPageOf(rows, limit);
    return { items: page.rows.map((row) => toEntry(row, actor.id)), nextCursor: page.nextCursor };
  }

  async approve(actor: AuthenticatedUser, origin: AuditOrigin, id: string): Promise<ClinicalAccessEntryDto> {
    return this.change(actor, origin, id, 'approve');
  }

  async revoke(actor: AuthenticatedUser, origin: AuditOrigin, id: string): Promise<ClinicalAccessEntryDto> {
    return this.change(actor, origin, id, 'revoke');
  }

  private async change(
    actor: AuthenticatedUser,
    origin: AuditOrigin,
    id: string,
    action: 'approve' | 'revoke',
  ): Promise<ClinicalAccessEntryDto> {
    return this.unitOfWork.run(actor.id, async (tx) => {
      await this.requireDirector(tx, actor);
      const locked = await tx.query<EntryRow>(`select ${COLUMNS} ${FROM} where tp.id = $1 for update of tp`, [
        id,
      ]);
      const entry = locked.rows[0];
      if (!entry) {
        throw ClinicalAccessErrors.notFound();
      }
      if (entry.user_id === actor.id) {
        throw ClinicalAccessErrors.ownAccess();
      }
      if (action === 'approve') {
        if (entry.state === 'approved') {
          throw ClinicalAccessErrors.invalidChange();
        }
        if (entry.employment_status === 'inactive') {
          throw ClinicalAccessErrors.employeeInactive();
        }
        if (entry.account_status === 'deactivated') {
          throw ClinicalAccessErrors.accountDeactivated();
        }
        // A new approval after a revocation replaces the old one; the audit log keeps both.
        await tx.query(
          `update therapist_profiles
              set clinical_access_approval_method = 'clinical_director', clinical_access_approved_by = $2,
                  clinical_access_approved_at = now(), clinical_access_revoked_at = null
            where id = $1`,
          [id, actor.id],
        );
      } else {
        if (entry.state !== 'approved') {
          throw ClinicalAccessErrors.invalidChange();
        }
        await tx.query('update therapist_profiles set clinical_access_revoked_at = now() where id = $1', [
          id,
        ]);
      }
      await this.audit.record(tx, origin, {
        action: `clinical_access.${action}`,
        outcome: 'success',
        entityType: 'therapist_profile',
        entityId: id,
        details: { from: entry.state, activeAssignments: entry.active_assignments },
      });
      const { rows } = await tx.query<EntryRow>(`select ${COLUMNS} ${FROM} where tp.id = $1`, [id]);
      return toEntry(rows[0]!, actor.id);
    });
  }

  private async requireDirector(executor: SqlExecutor, actor: AuthenticatedUser): Promise<void> {
    const { rows } = await executor.query<{ allowed: boolean }>(
      'select is_active_clinical_director($1) as allowed',
      [actor.id],
    );
    if (rows[0]?.allowed !== true) {
      throw ClinicalAccessErrors.notDirector();
    }
  }
}
