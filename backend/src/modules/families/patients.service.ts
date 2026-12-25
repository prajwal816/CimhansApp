import { Inject, Injectable } from '@nestjs/common';
import { type AuthenticatedUser } from '../../core/auth/authenticated-user';
import { type AuditOrigin, AuditService } from '../../core/audit/audit.service';
import { DATABASE, type Database, type SqlExecutor } from '../../core/database/database';
import { likeTerm, parameters } from '../../core/database/sql-parameters';
import { UnitOfWork } from '../../core/database/unit-of-work';
import { AppError } from '../../core/errors/problem-details';
import { staleVersion } from '../../core/http/if-match';
import { decodeKeyCursor, DEFAULT_PAGE_SIZE, keyPageOf } from '../../core/http/pagination';
import { resolveBranch } from '../clinic/branches';
import { type UserStatus } from '../permissions/roles.dto';
import { checkDateOfBirth } from './children.service';
import {
  type AddGuardianLinkDto,
  type AdminPatientDto,
  type AdminPatientPageDto,
  type CreatePatientDto,
  type GuardianLinkDto,
  type PatientListQueryDto,
  type PatientStatus,
  type UpdatePatientDto,
} from './families.dto';
import {
  CURRENT_LINK,
  guardianLink,
  IS_MINOR,
  PATIENT_FROM,
  PATIENT_SUMMARY_COLUMNS,
  patientDetail,
  type PatientSummaryRow,
  toPatientSummary,
} from './family-queries';

export const PatientErrors = {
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
  verifiedGuardianRequired: () =>
    new AppError(
      409,
      'verified_guardian_required',
      'A patient under 18 needs a verified guardian before they can be activated.',
    ),
  activeAssignments: () =>
    new AppError(409, 'active_assignments', 'End the patient\u2019s therapist assignments first.'),
  pendingLinks: () =>
    new AppError(409, 'conflict', 'Decide the guardian links waiting for verification first.'),
  unknownParent: () =>
    new AppError(422, 'invalid_reference', 'A record this request refers to does not exist.', undefined, [
      { field: 'parentEmail', message: 'no parent account has this email' },
    ]),
  parentDeactivated: () => new AppError(409, 'account_deactivated', 'This account is deactivated.'),
  linkExists: () =>
    new AppError(409, 'already_exists', 'This parent already has a link to this patient, in some status.'),
};

export type PatientAction = 'activate' | 'hold' | 'resume' | 'discharge' | 'readmit' | 'archive';

/** The explicit actions on the lifecycle the database enforces (PRD §7.6, decision 8). */
const TRANSITIONS: Readonly<Record<PatientAction, { from: readonly PatientStatus[]; to: PatientStatus }>> = {
  activate: { from: ['prospective'], to: 'active' },
  hold: { from: ['active'], to: 'on_hold' },
  resume: { from: ['on_hold'], to: 'active' },
  discharge: { from: ['active', 'on_hold'], to: 'discharged' },
  readmit: { from: ['discharged'], to: 'active' },
  archive: { from: ['prospective', 'discharged'], to: 'archived' },
};

interface LockedPatient {
  id: string;
  status: PatientStatus;
  version: number;
  is_minor: boolean;
}

/**
 * Administrative patient records (ADM-02): demographics and statuses, never clinical content.
 * Patients are never deleted; each status change locks the row, so a concurrent change sees the
 * new status, and patient numbers come from the database sequence, so two activations never
 * share one.
 */
@Injectable()
export class PatientsService {
  constructor(
    @Inject(DATABASE) private readonly db: Database,
    private readonly unitOfWork: UnitOfWork,
    private readonly audit: AuditService,
  ) {}

  async list(query: PatientListQueryDto): Promise<AdminPatientPageDto> {
    const limit = query.limit ?? DEFAULT_PAGE_SIZE;
    const cursor = decodeKeyCursor(query.cursor);
    const { values, p } = parameters();
    const where: string[] = [];
    if (query.q) {
      const term = p(likeTerm(query.q));
      where.push(`(concat_ws(' ', p.first_name, p.last_name) ilike '%' || ${term} || '%'
                   or p.preferred_name ilike '%' || ${term} || '%'
                   or p.patient_number ilike '%' || ${term} || '%')`);
    }
    if (query.status) {
      where.push(`p.status = ${p(query.status)}`);
    }
    if (query.branchCode) {
      where.push(`b.code = ${p(query.branchCode)}`);
    }
    if (cursor) {
      where.push(
        `(lower(concat_ws(' ', p.first_name, p.last_name)), p.id) > (${p(cursor.key)}, ${p(cursor.id)}::uuid)`,
      );
    }
    const { rows } = await this.db.query<PatientSummaryRow>(
      `select ${PATIENT_SUMMARY_COLUMNS} ${PATIENT_FROM}
        ${where.length > 0 ? `where ${where.join(' and ')}` : ''}
        order by lower(concat_ws(' ', p.first_name, p.last_name)), p.id
        limit ${p(limit + 1)}`,
      values,
    );
    const page = keyPageOf(rows, limit);
    return { items: page.rows.map(toPatientSummary), nextCursor: page.nextCursor };
  }

  async get(id: string): Promise<AdminPatientDto> {
    const patient = await patientDetail(this.db, id);
    if (!patient) {
      throw PatientErrors.notFound();
    }
    return patient;
  }

  /** A prospective patient registered by staff, e.g. at the front desk; guardians are linked next. */
  async create(
    actor: AuthenticatedUser,
    origin: AuditOrigin,
    body: CreatePatientDto,
  ): Promise<AdminPatientDto> {
    return this.unitOfWork.run(actor.id, async (tx) => {
      await checkDateOfBirth(tx, body.dateOfBirth);
      const branchId = await resolveBranch(tx, body.branchCode);
      const { rows } = await tx.query<{ id: string }>(
        `insert into patient_profiles (branch_id, first_name, last_name, preferred_name, date_of_birth,
                                       preferred_language, registered_by_user_id)
         values ($1, $2, $3, $4, $5, $6, $7) returning id`,
        [
          branchId,
          body.firstName,
          body.lastName ?? null,
          body.preferredName ?? null,
          body.dateOfBirth,
          body.preferredLanguage,
          actor.id,
        ],
      );
      const id = rows[0]!.id;
      await this.audit.record(tx, origin, {
        action: 'patient.create',
        outcome: 'success',
        entityType: 'patient',
        entityId: id,
        patientId: id,
      });
      return (await patientDetail(tx, id))!;
    });
  }

  async update(
    actor: AuthenticatedUser,
    origin: AuditOrigin,
    id: string,
    version: number,
    body: UpdatePatientDto,
  ): Promise<AdminPatientDto> {
    const changed = Object.keys(body).filter((key) => body[key as keyof UpdatePatientDto] !== undefined);
    if (changed.length === 0) {
      throw PatientErrors.noChange();
    }
    return this.unitOfWork.run(actor.id, async (tx) => {
      const patient = await this.lock(tx, id);
      if (patient.version !== version) {
        throw staleVersion();
      }
      if (patient.status === 'archived') {
        throw PatientErrors.invalidChange();
      }
      if (body.dateOfBirth !== undefined) {
        await checkDateOfBirth(tx, body.dateOfBirth);
      }
      const columns: Record<string, unknown> = {};
      const set = (column: string, value: unknown) => {
        if (value !== undefined) {
          columns[column] = value;
        }
      };
      set('first_name', body.firstName);
      set('last_name', body.lastName);
      set('preferred_name', body.preferredName);
      set('date_of_birth', body.dateOfBirth);
      set('preferred_language', body.preferredLanguage);
      if (body.branchCode !== undefined) {
        columns.branch_id = await resolveBranch(tx, body.branchCode);
      }
      const { values, p } = parameters();
      const assignments = Object.entries(columns).map(([column, value]) => `${column} = ${p(value)}`);
      await tx.query(`update patient_profiles set ${assignments.join(', ')} where id = ${p(id)}`, values);
      await this.audit.record(tx, origin, {
        action: 'patient.update',
        outcome: 'success',
        entityType: 'patient',
        entityId: id,
        patientId: id,
        details: { fields: changed.sort().join(',') },
      });
      return (await patientDetail(tx, id))!;
    });
  }

  async transition(
    actor: AuthenticatedUser,
    origin: AuditOrigin,
    id: string,
    action: PatientAction,
  ): Promise<AdminPatientDto> {
    const { from, to } = TRANSITIONS[action];
    return this.unitOfWork.run(actor.id, async (tx) => {
      const patient = await this.lock(tx, id);
      if (!from.includes(patient.status)) {
        throw PatientErrors.invalidChange();
      }
      if ((action === 'activate' || action === 'readmit') && patient.is_minor) {
        // The database checks first activations (CH006); readmission is held to the same rule.
        const { rows } = await tx.query<{ found: boolean }>(
          `select exists (select 1 from guardian_relationships gr where gr.patient_id = $1 and ${CURRENT_LINK}) as found`,
          [id],
        );
        if (rows[0]?.found !== true) {
          throw PatientErrors.verifiedGuardianRequired();
        }
      }
      if (action === 'discharge') {
        const { rows } = await tx.query<{ found: boolean }>(
          `select exists (select 1 from therapist_assignments where patient_id = $1 and status = 'active') as found`,
          [id],
        );
        if (rows[0]?.found === true) {
          throw PatientErrors.activeAssignments();
        }
      }
      if (action === 'archive') {
        const { rows } = await tx.query<{ found: boolean }>(
          `select exists (select 1 from guardian_relationships
                           where patient_id = $1 and verification_status = 'pending') as found`,
          [id],
        );
        if (rows[0]?.found === true) {
          throw PatientErrors.pendingLinks();
        }
      }
      if (action === 'activate') {
        await tx.query(
          `update patient_profiles
              set status = 'active',
                  patient_number = coalesce(patient_number, next_patient_number()),
                  activated_at = coalesce(activated_at, now()),
                  activated_by = coalesce(activated_by, $2)
            where id = $1`,
          [id, actor.id],
        );
      } else {
        await tx.query('update patient_profiles set status = $2 where id = $1', [id, to]);
      }
      await this.audit.record(tx, origin, {
        action: `patient.${action}`,
        outcome: 'success',
        entityType: 'patient',
        entityId: id,
        patientId: id,
        details: { from: patient.status },
      });
      return (await patientDetail(tx, id))!;
    });
  }

  /**
   * Links an existing parent account, found by its exact email, as a pending guardian (decision
   * 9). Nothing is linked from matching names, dates of birth or phone numbers.
   */
  async addGuardianLink(
    actor: AuthenticatedUser,
    origin: AuditOrigin,
    patientId: string,
    body: AddGuardianLinkDto,
  ): Promise<GuardianLinkDto> {
    return this.unitOfWork.run(actor.id, async (tx) => {
      const patient = await this.lock(tx, patientId);
      if (patient.status === 'archived') {
        throw PatientErrors.invalidChange();
      }
      const parent = await tx.query<{ parent_profile_id: string; status: UserStatus }>(
        `select pp.id as parent_profile_id, u.status
           from users u join parent_profiles pp on pp.user_id = u.id
          where lower(u.email) = lower($1) and u.account_type = 'parent'`,
        [body.parentEmail],
      );
      const found = parent.rows[0];
      if (!found) {
        throw PatientErrors.unknownParent();
      }
      if (found.status === 'deactivated') {
        throw PatientErrors.parentDeactivated();
      }
      const existing = await tx.query<{ found: boolean }>(
        `select exists (select 1 from guardian_relationships where patient_id = $1 and parent_profile_id = $2) as found`,
        [patientId, found.parent_profile_id],
      );
      if (existing.rows[0]?.found === true) {
        throw PatientErrors.linkExists();
      }
      const { rows } = await tx.query<{ id: string }>(
        `insert into guardian_relationships (patient_id, parent_profile_id, relationship, relationship_note)
         values ($1, $2, $3, $4) returning id`,
        [patientId, found.parent_profile_id, body.relationship, body.relationshipNote ?? null],
      );
      const linkId = rows[0]!.id;
      await this.audit.record(tx, origin, {
        action: 'guardian_link.create',
        outcome: 'success',
        entityType: 'guardian_link',
        entityId: linkId,
        patientId,
        details: { relationship: body.relationship },
      });
      return (await guardianLink(tx, linkId))!;
    });
  }

  private async lock(tx: SqlExecutor, id: string): Promise<LockedPatient> {
    const { rows } = await tx.query<LockedPatient>(
      `select p.id, p.status, p.version, ${IS_MINOR} as is_minor from patient_profiles p where p.id = $1 for update`,
      [id],
    );
    if (!rows[0]) {
      throw PatientErrors.notFound();
    }
    return rows[0];
  }
}
