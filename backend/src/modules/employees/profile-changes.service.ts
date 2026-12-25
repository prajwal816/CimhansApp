import { Inject, Injectable } from '@nestjs/common';
import { type AuthenticatedUser } from '../../core/auth/authenticated-user';
import { type AuditOrigin, AuditService } from '../../core/audit/audit.service';
import { DATABASE, type Database, type SqlExecutor } from '../../core/database/database';
import { UnitOfWork } from '../../core/database/unit-of-work';
import { AppError } from '../../core/errors/problem-details';
import { decodeCursor, DEFAULT_PAGE_SIZE, pageOf } from '../../core/http/pagination';
import {
  type DirectoryCategory,
  type OwnProfessionalProfileDto,
  type ProfileChangeDto,
  type ProfileChangeListQueryDto,
  type ProfileChangePageDto,
  type ProposeProfileChangeDto,
} from './employees.dto';
import { profileChangeRows, profileValuesOf, toProfileChange } from './employee-queries';

export const ProfileChangeErrors = {
  notFound: () => new AppError(404, 'not_found', 'The requested resource was not found.'),
  therapistsOnly: () => new AppError(403, 'forbidden', 'Professional profiles belong to therapist accounts.'),
  closed: () =>
    new AppError(
      409,
      'invalid_status_change',
      'This change is not allowed in the record\u2019s current state.',
    ),
} as const;

interface OwnEmployeeRow {
  id: string;
  full_name: string;
  designation: string;
  directory_category: string;
  directory_visible: boolean;
  bio: string | null;
  experience_years: number | null;
  consultation_languages: string[];
  specializations: string[] | null;
}

/**
 * Professional profile changes (THR-12): a therapist proposes biography, experience, languages and
 * specialisations; families keep seeing the approved values until an admin with employees.manage
 * approves. One proposal waits at a time; a new one replaces it (the old one is withdrawn).
 */
@Injectable()
export class ProfileChangesService {
  constructor(
    @Inject(DATABASE) private readonly db: Database,
    private readonly unitOfWork: UnitOfWork,
    private readonly audit: AuditService,
  ) {}

  // ─── Admin review ──────────────────────────────────────────────────────

  async list(query: ProfileChangeListQueryDto): Promise<ProfileChangePageDto> {
    const limit = query.limit ?? DEFAULT_PAGE_SIZE;
    const cursor = decodeCursor(query.cursor);
    const rows = await profileChangeRows(
      this.db,
      `c.status = $1 and ($2::timestamptz is null or (c.submitted_at, c.id) < ($2::timestamptz, $3::uuid))
       order by c.submitted_at desc, c.id desc limit $4`,
      [query.status ?? 'pending', cursor?.at ?? null, cursor?.id ?? null, limit + 1],
    );
    const page = pageOf(rows, limit);
    return { items: page.rows.map(toProfileChange), nextCursor: page.nextCursor };
  }

  async decide(
    actor: AuthenticatedUser,
    origin: AuditOrigin,
    id: string,
    decision: { approve: true } | { approve: false; note: string },
  ): Promise<ProfileChangeDto> {
    return this.unitOfWork.run(actor.id, async (tx) => {
      const { rows } = await tx.query<{
        status: string;
        employee_profile_id: string;
        bio: string | null;
        experience_years: number | null;
        consultation_languages: string[];
        specializations: string[];
      }>(
        `select status, employee_profile_id, bio, experience_years, consultation_languages, specializations
           from employee_profile_changes where id = $1 for update`,
        [id],
      );
      const change = rows[0];
      if (!change) {
        throw ProfileChangeErrors.notFound();
      }
      if (change.status !== 'pending') {
        throw ProfileChangeErrors.closed();
      }
      if (decision.approve) {
        await tx.query(
          'update employee_profiles set bio = $2, experience_years = $3, consultation_languages = $4 where id = $1',
          [change.employee_profile_id, change.bio, change.experience_years, change.consultation_languages],
        );
        await tx.query('update therapist_profiles set specializations = $2 where employee_profile_id = $1', [
          change.employee_profile_id,
          change.specializations,
        ]);
      }
      await tx.query(
        `update employee_profile_changes
            set status = $2, reviewed_by = $3, reviewed_at = now(), review_note = $4
          where id = $1`,
        [id, decision.approve ? 'approved' : 'rejected', actor.id, decision.approve ? null : decision.note],
      );
      await this.audit.record(tx, origin, {
        action: decision.approve ? 'profile_change.approve' : 'profile_change.reject',
        outcome: 'success',
        entityType: 'employee_profile_change',
        entityId: id,
        details: { employeeProfileId: change.employee_profile_id },
      });
      return toProfileChange((await profileChangeRows(tx, 'c.id = $1', [id]))[0]!);
    });
  }

  // ─── The therapist's own profile ───────────────────────────────────────

  async own(user: AuthenticatedUser): Promise<OwnProfessionalProfileDto> {
    return this.ownProfile(this.db, user, await this.ownEmployee(this.db, user));
  }

  async propose(
    user: AuthenticatedUser,
    origin: AuditOrigin,
    body: ProposeProfileChangeDto,
  ): Promise<OwnProfessionalProfileDto> {
    return this.unitOfWork.run(user.id, async (tx) => {
      const employee = await this.ownEmployee(tx, user, true);
      const replaced = await tx.query(
        "update employee_profile_changes set status = 'withdrawn' where employee_profile_id = $1 and status = 'pending'",
        [employee.id],
      );
      const { rows } = await tx.query<{ id: string }>(
        `insert into employee_profile_changes (employee_profile_id, bio, experience_years, consultation_languages,
                                               specializations, submitted_by)
         values ($1, $2, $3, $4, $5, $6) returning id`,
        [
          employee.id,
          body.bio !== undefined ? body.bio : employee.bio,
          body.experienceYears !== undefined ? body.experienceYears : employee.experience_years,
          body.languages ?? employee.consultation_languages,
          body.specializations ?? employee.specializations ?? [],
          user.id,
        ],
      );
      await this.audit.record(tx, origin, {
        action: 'profile_change.submit',
        outcome: 'success',
        entityType: 'employee_profile_change',
        entityId: rows[0]!.id,
        details: { employeeProfileId: employee.id, replacedPending: replaced.affectedRows > 0 },
      });
      return this.ownProfile(tx, user, employee);
    });
  }

  async withdraw(user: AuthenticatedUser, origin: AuditOrigin): Promise<void> {
    await this.unitOfWork.run(user.id, async (tx) => {
      const employee = await this.ownEmployee(tx, user, true);
      const { rows } = await tx.query<{ id: string }>(
        `update employee_profile_changes set status = 'withdrawn'
          where employee_profile_id = $1 and status = 'pending' returning id`,
        [employee.id],
      );
      if (!rows[0]) {
        throw ProfileChangeErrors.notFound();
      }
      await this.audit.record(tx, origin, {
        action: 'profile_change.withdraw',
        outcome: 'success',
        entityType: 'employee_profile_change',
        entityId: rows[0].id,
        details: { employeeProfileId: employee.id },
      });
    });
  }

  private async ownEmployee(
    executor: SqlExecutor,
    user: AuthenticatedUser,
    lock = false,
  ): Promise<OwnEmployeeRow> {
    if (user.accountType !== 'therapist') {
      throw ProfileChangeErrors.therapistsOnly();
    }
    const { rows } = await executor.query<OwnEmployeeRow>(
      `select ep.id, ep.full_name, ep.designation, ep.directory_category, ep.directory_visible, ep.bio,
              ep.experience_years, ep.consultation_languages, tp.specializations
         from employee_profiles ep
         left join therapist_profiles tp on tp.employee_profile_id = ep.id
        where ep.user_id = $1
        ${lock ? 'for update of ep' : ''}`,
      [user.id],
    );
    const employee = rows[0];
    if (!employee) {
      throw ProfileChangeErrors.notFound();
    }
    return employee;
  }

  private async ownProfile(
    executor: SqlExecutor,
    user: AuthenticatedUser,
    employee: OwnEmployeeRow,
  ): Promise<OwnProfessionalProfileDto> {
    // Read again: an approval in this transaction may have changed the approved values.
    const current = await this.ownEmployee(executor, user);
    const pending = (
      await profileChangeRows(executor, "c.employee_profile_id = $1 and c.status = 'pending'", [employee.id])
    )[0];
    const decided = (
      await profileChangeRows(
        executor,
        `c.employee_profile_id = $1 and c.status in ('approved', 'rejected')
         order by c.reviewed_at desc, c.id desc limit 1`,
        [employee.id],
      )
    )[0];
    return {
      employeeProfileId: current.id,
      fullName: current.full_name,
      designation: current.designation,
      category: current.directory_category as DirectoryCategory,
      directoryPublished: current.directory_visible,
      current: profileValuesOf(current),
      pendingChange: pending
        ? {
            id: pending.id,
            submittedAt: pending.submitted_at,
            proposed: toProfileChange(pending).proposed,
          }
        : null,
      lastDecision:
        decided && decided.reviewed_at
          ? {
              status: decided.status as 'approved' | 'rejected',
              reviewedAt: decided.reviewed_at,
              reviewNote: decided.review_note,
            }
          : null,
    };
  }
}
