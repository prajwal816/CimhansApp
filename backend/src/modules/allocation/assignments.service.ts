import { Inject, Injectable } from '@nestjs/common';
import { type AuthenticatedUser } from '../../core/auth/authenticated-user';
import { type AuditOrigin, AuditService } from '../../core/audit/audit.service';
import { DATABASE, type Database, type SqlExecutor } from '../../core/database/database';
import { likeTerm, parameters } from '../../core/database/sql-parameters';
import { UnitOfWork } from '../../core/database/unit-of-work';
import { AppError } from '../../core/errors/problem-details';
import {
  decodeCursor,
  decodeKeyCursor,
  DEFAULT_PAGE_SIZE,
  keyPageOf,
  pageOf,
} from '../../core/http/pagination';
import { type EmploymentStatus } from '../employees/employees.dto';
import { type AssignmentRole, type PatientStatus } from '../families/families.dto';
import { DISPLAY_NAME } from '../families/family-queries';
import {
  type AllocatableTherapistPageDto,
  type AllocatableTherapistQueryDto,
  type AssignmentDto,
  type AssignmentPageDto,
  type AssignmentQueryDto,
  type AssignmentStatus,
  type CreateAssignmentDto,
  type TransferAssignmentDto,
  type TransferResultDto,
} from './allocation.dto';

export const AssignmentErrors = {
  notFound: () => new AppError(404, 'not_found', 'The requested resource was not found.'),
  unknownPatient: () =>
    new AppError(422, 'invalid_reference', 'A record this request refers to does not exist.', undefined, [
      { field: 'patientId', message: 'patientId does not name a patient' },
    ]),
  unknownTherapist: () =>
    new AppError(422, 'invalid_reference', 'A record this request refers to does not exist.', undefined, [
      { field: 'therapistProfileId', message: 'therapistProfileId does not name a therapist' },
    ]),
  unknownService: () =>
    new AppError(422, 'invalid_reference', 'A record this request refers to does not exist.', undefined, [
      { field: 'serviceCode', message: 'serviceCode must name an active clinical service' },
    ]),
  patientNotInCare: () =>
    new AppError(
      409,
      'invalid_status_change',
      'Therapists are assigned to patients who are active or on hold.',
    ),
  ended: () =>
    new AppError(
      409,
      'invalid_status_change',
      'This change is not allowed in the record\u2019s current state.',
    ),
  accessNotApproved: () =>
    new AppError(
      409,
      'clinical_access_not_approved',
      'This therapist\u2019s clinical access is not approved.',
    ),
  accountNotActive: () => new AppError(409, 'conflict', 'This therapist has no active therapist account.'),
  employeeInactive: () => new AppError(409, 'employee_inactive', 'This employee is no longer active.'),
  serviceNotOffered: () => new AppError(422, 'rule_violated', 'This therapist does not offer the service.'),
  duplicate: () =>
    new AppError(
      409,
      'already_exists',
      'This therapist is already assigned to this patient for this service.',
    ),
  sameTherapist: () => new AppError(422, 'rule_violated', 'A transfer goes to another therapist.'),
  startsInPast: () =>
    new AppError(422, 'validation_failed', 'Some of the information is not valid.', undefined, [
      { field: 'startsOn', message: 'startsOn must not be before today' },
    ]),
};

const ASSIGNMENT_COLUMNS = `
  ta.id, ta.status, ta.assignment_role as role, ta.starts_on, ta.ends_on, ta.end_reason, ta.created_at,
  p.id as patient_id, ${DISPLAY_NAME} as patient_name, p.patient_number, p.status as patient_status,
  tp.id as therapist_profile_id, ep.full_name as therapist_name, ep.designation,
  s.code as service_code, s.name as service_name, au.full_name as assigned_by_name, xu.full_name as ended_by_name,
  to_char(ta.created_at at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"') as cursor_at`;

const ASSIGNMENT_FROM = `
  from therapist_assignments ta
  join patient_profiles p on p.id = ta.patient_id
  join therapist_profiles tp on tp.id = ta.therapist_profile_id
  join employee_profiles ep on ep.id = tp.employee_profile_id
  left join services s on s.id = ta.service_id
  join users au on au.id = ta.assigned_by
  left join users xu on xu.id = ta.ended_by`;

interface AssignmentRow {
  id: string;
  status: AssignmentStatus;
  role: AssignmentRole;
  starts_on: string;
  ends_on: string | null;
  end_reason: string | null;
  created_at: Date;
  patient_id: string;
  patient_name: string;
  patient_number: string | null;
  patient_status: PatientStatus;
  therapist_profile_id: string;
  therapist_name: string;
  designation: string;
  service_code: string | null;
  service_name: string | null;
  assigned_by_name: string;
  ended_by_name: string | null;
  cursor_at: string;
}

const toAssignment = (row: AssignmentRow): AssignmentDto => ({
  id: row.id,
  status: row.status,
  role: row.role,
  startsOn: row.starts_on,
  endsOn: row.ends_on,
  endReason: row.end_reason,
  patient: {
    id: row.patient_id,
    displayName: row.patient_name,
    patientNumber: row.patient_number,
    status: row.patient_status,
  },
  therapist: {
    therapistProfileId: row.therapist_profile_id,
    name: row.therapist_name,
    designation: row.designation,
  },
  service: row.service_code && row.service_name ? { code: row.service_code, name: row.service_name } : null,
  assignedBy: row.assigned_by_name,
  assignedAt: row.created_at,
  endedBy: row.ended_by_name,
});

/** An eligible therapist for allocation (decision 11): active therapist account and approved access. */
const ALLOCATABLE = `
  ep.employment_status <> 'inactive'
  and u.status = 'active' and u.account_type = 'therapist'
  and tp.clinical_access_approved_at is not null and tp.clinical_access_revoked_at is null`;

interface TherapistRow {
  id: string;
  employee_id: string;
  full_name: string;
  designation: string;
  employment_status: EmploymentStatus;
  accepts_new_patients: boolean;
  services: Array<{ code: string; name: string }>;
  active_assignments: number;
  sort_key: string;
}

interface LockedAssignment {
  id: string;
  status: AssignmentStatus;
  patient_id: string;
  therapist_profile_id: string;
  service_id: string | null;
  service_code: string | null;
  role: AssignmentRole;
  starts_on: string;
}

/**
 * Allocation (ADM-05): which therapist works with which patient for which service, with history.
 * The patient's row is locked for every change, so concurrent assignments and transfers for one
 * patient run one after another; the database also refuses a second active assignment of the
 * same therapist, patient and service, and allows only active → ended.
 */
@Injectable()
export class AssignmentsService {
  constructor(
    @Inject(DATABASE) private readonly db: Database,
    private readonly unitOfWork: UnitOfWork,
    private readonly audit: AuditService,
  ) {}

  /** Newest first: current assignments and their history. */
  async list(query: AssignmentQueryDto): Promise<AssignmentPageDto> {
    const limit = query.limit ?? DEFAULT_PAGE_SIZE;
    const cursor = decodeCursor(query.cursor);
    const { values, p } = parameters();
    const where: string[] = [];
    if (query.patientId) {
      where.push(`ta.patient_id = ${p(query.patientId)}`);
    }
    if (query.therapistProfileId) {
      where.push(`ta.therapist_profile_id = ${p(query.therapistProfileId)}`);
    }
    if (query.serviceCode) {
      where.push(`s.code = ${p(query.serviceCode)}`);
    }
    if (query.status) {
      where.push(`ta.status = ${p(query.status)}`);
    }
    if (cursor) {
      where.push(`(ta.created_at, ta.id) < (${p(cursor.at)}::timestamptz, ${p(cursor.id)}::uuid)`);
    }
    const { rows } = await this.db.query<AssignmentRow>(
      `select ${ASSIGNMENT_COLUMNS} ${ASSIGNMENT_FROM}
        ${where.length > 0 ? `where ${where.join(' and ')}` : ''}
        order by ta.created_at desc, ta.id desc
        limit ${p(limit + 1)}`,
      values,
    );
    const page = pageOf(rows, limit);
    return { items: page.rows.map(toAssignment), nextCursor: page.nextCursor };
  }

  /** Therapists who can be assigned, optionally only those offering a service. */
  async therapists(query: AllocatableTherapistQueryDto): Promise<AllocatableTherapistPageDto> {
    const limit = query.limit ?? DEFAULT_PAGE_SIZE;
    const cursor = decodeKeyCursor(query.cursor);
    const { values, p } = parameters();
    const where = [ALLOCATABLE];
    if (query.serviceCode) {
      where.push(`exists (select 1 from employee_services es join services s on s.id = es.service_id
                           where es.employee_profile_id = ep.id and es.is_active and s.is_active
                             and s.code = ${p(query.serviceCode)})`);
    }
    if (query.q) {
      where.push(`ep.full_name ilike '%' || ${p(likeTerm(query.q))} || '%'`);
    }
    if (cursor) {
      where.push(`(lower(ep.full_name), tp.id) > (${p(cursor.key)}, ${p(cursor.id)}::uuid)`);
    }
    const { rows } = await this.db.query<TherapistRow>(
      `select tp.id, ep.id as employee_id, ep.full_name, ep.designation, ep.employment_status, tp.accepts_new_patients,
              coalesce((select json_agg(json_build_object('code', s.code, 'name', s.name) order by s.sort_order, s.name)
                          from employee_services es join services s on s.id = es.service_id
                         where es.employee_profile_id = ep.id and es.is_active and s.is_active), '[]') as services,
              (select count(*)::int from therapist_assignments ta
                where ta.therapist_profile_id = tp.id and ta.status = 'active') as active_assignments,
              lower(ep.full_name) as sort_key
         from therapist_profiles tp
         join employee_profiles ep on ep.id = tp.employee_profile_id
         join users u on u.id = ep.user_id
        where ${where.join(' and ')}
        order by lower(ep.full_name), tp.id
        limit ${p(limit + 1)}`,
      values,
    );
    const page = keyPageOf(rows, limit);
    return {
      items: page.rows.map((row) => ({
        therapistProfileId: row.id,
        employeeId: row.employee_id,
        fullName: row.full_name,
        designation: row.designation,
        employmentStatus: row.employment_status,
        acceptsNewPatients: row.accepts_new_patients,
        services: row.services,
        activeAssignments: row.active_assignments,
      })),
      nextCursor: page.nextCursor,
    };
  }

  async create(
    actor: AuthenticatedUser,
    origin: AuditOrigin,
    body: CreateAssignmentDto,
  ): Promise<AssignmentDto> {
    return this.unitOfWork.run(actor.id, async (tx) => {
      await this.lockPatientInCare(tx, body.patientId, AssignmentErrors.unknownPatient);
      const serviceId = await this.clinicalService(tx, body.serviceCode);
      await this.checkTherapist(tx, body.therapistProfileId, serviceId);
      if (body.startsOn !== undefined) {
        const { rows } = await tx.query<{ past: boolean }>('select $1::date < clinic_today() as past', [
          body.startsOn,
        ]);
        if (rows[0]?.past === true) {
          throw AssignmentErrors.startsInPast();
        }
      }
      const id = await this.insert(tx, actor, {
        patientId: body.patientId,
        therapistProfileId: body.therapistProfileId,
        serviceId,
        role: body.role ?? 'primary',
        startsOn: body.startsOn ?? null,
      });
      await this.audit.record(tx, origin, {
        action: 'assignment.create',
        outcome: 'success',
        entityType: 'therapist_assignment',
        entityId: id,
        patientId: body.patientId,
        details: { serviceCode: body.serviceCode, role: body.role ?? 'primary' },
      });
      return this.get(tx, id);
    });
  }

  async end(
    actor: AuthenticatedUser,
    origin: AuditOrigin,
    id: string,
    reason: string,
  ): Promise<AssignmentDto> {
    return this.unitOfWork.run(actor.id, async (tx) => {
      await this.lockPatient(tx, await this.patientOf(tx, id));
      const assignment = await this.lockActive(tx, id);
      await this.close(tx, actor, assignment, reason);
      await this.audit.record(tx, origin, {
        action: 'assignment.end',
        outcome: 'success',
        entityType: 'therapist_assignment',
        entityId: id,
        patientId: assignment.patient_id,
      });
      return this.get(tx, id);
    });
  }

  /** Ends the assignment and starts the same service with another therapist, in one transaction. */
  async transfer(
    actor: AuthenticatedUser,
    origin: AuditOrigin,
    id: string,
    body: TransferAssignmentDto,
  ): Promise<TransferResultDto> {
    return this.unitOfWork.run(actor.id, async (tx) => {
      await this.lockPatientInCare(tx, await this.patientOf(tx, id), AssignmentErrors.notFound);
      const assignment = await this.lockActive(tx, id);
      if (assignment.therapist_profile_id === body.therapistProfileId) {
        throw AssignmentErrors.sameTherapist();
      }
      if (assignment.service_id) {
        await this.clinicalService(tx, assignment.service_code!);
      }
      await this.checkTherapist(tx, body.therapistProfileId, assignment.service_id);
      await this.close(tx, actor, assignment, body.reason);
      const createdId = await this.insert(tx, actor, {
        patientId: assignment.patient_id,
        therapistProfileId: body.therapistProfileId,
        serviceId: assignment.service_id,
        role: body.role ?? assignment.role,
        startsOn: null,
      });
      await this.audit.record(tx, origin, {
        action: 'assignment.transfer',
        outcome: 'success',
        entityType: 'therapist_assignment',
        entityId: id,
        patientId: assignment.patient_id,
        details: { to: createdId },
      });
      return { ended: await this.get(tx, id), created: await this.get(tx, createdId) };
    });
  }

  private async get(executor: SqlExecutor, id: string): Promise<AssignmentDto> {
    const { rows } = await executor.query<AssignmentRow>(
      `select ${ASSIGNMENT_COLUMNS} ${ASSIGNMENT_FROM} where ta.id = $1`,
      [id],
    );
    return toAssignment(rows[0]!);
  }

  /**
   * Every change locks the patient first, then the assignment: one order everywhere, so
   * concurrent changes for the same patient wait for each other instead of deadlocking.
   */
  private async lockPatient(tx: SqlExecutor, patientId: string): Promise<PatientStatus | undefined> {
    const { rows } = await tx.query<{ status: PatientStatus }>(
      'select status from patient_profiles where id = $1 for update',
      [patientId],
    );
    return rows[0]?.status;
  }

  private async lockPatientInCare(
    tx: SqlExecutor,
    patientId: string,
    missing: () => AppError,
  ): Promise<void> {
    const status = await this.lockPatient(tx, patientId);
    if (!status) {
      throw missing();
    }
    if (status !== 'active' && status !== 'on_hold') {
      throw AssignmentErrors.patientNotInCare();
    }
  }

  private async patientOf(tx: SqlExecutor, assignmentId: string): Promise<string> {
    const { rows } = await tx.query<{ patient_id: string }>(
      'select patient_id from therapist_assignments where id = $1',
      [assignmentId],
    );
    if (!rows[0]) {
      throw AssignmentErrors.notFound();
    }
    return rows[0].patient_id;
  }

  private async lockActive(tx: SqlExecutor, id: string): Promise<LockedAssignment> {
    const { rows } = await tx.query<LockedAssignment>(
      `select ta.id, ta.status, ta.patient_id, ta.therapist_profile_id, ta.service_id, s.code as service_code,
              ta.assignment_role as role, ta.starts_on
         from therapist_assignments ta left join services s on s.id = ta.service_id
        where ta.id = $1
          for update of ta`,
      [id],
    );
    const assignment = rows[0];
    if (!assignment) {
      throw AssignmentErrors.notFound();
    }
    if (assignment.status !== 'active') {
      throw AssignmentErrors.ended();
    }
    return assignment;
  }

  private async clinicalService(tx: SqlExecutor, code: string): Promise<string> {
    const { rows } = await tx.query<{ id: string }>(
      'select id from services where code = $1 and is_active and is_clinical',
      [code],
    );
    if (!rows[0]) {
      throw AssignmentErrors.unknownService();
    }
    return rows[0].id;
  }

  /** The therapist is eligible: active therapist account, approved access, employed, offers the service. */
  private async checkTherapist(
    tx: SqlExecutor,
    therapistProfileId: string,
    serviceId: string | null,
  ): Promise<void> {
    const { rows } = await tx.query<{
      employment_status: EmploymentStatus;
      account_status: string | null;
      account_type: string | null;
      approved: boolean;
      offers: boolean;
    }>(
      `select ep.employment_status, u.status as account_status, u.account_type,
              tp.clinical_access_approved_at is not null and tp.clinical_access_revoked_at is null as approved,
              $2::uuid is null or exists (select 1 from employee_services es
                                           where es.employee_profile_id = ep.id and es.service_id = $2 and es.is_active) as offers
         from therapist_profiles tp
         join employee_profiles ep on ep.id = tp.employee_profile_id
         left join users u on u.id = ep.user_id
        where tp.id = $1
          for share of tp`,
      [therapistProfileId, serviceId],
    );
    const therapist = rows[0];
    if (!therapist) {
      throw AssignmentErrors.unknownTherapist();
    }
    if (therapist.employment_status === 'inactive') {
      throw AssignmentErrors.employeeInactive();
    }
    if (therapist.account_status !== 'active' || therapist.account_type !== 'therapist') {
      throw AssignmentErrors.accountNotActive();
    }
    if (!therapist.approved) {
      throw AssignmentErrors.accessNotApproved();
    }
    if (!therapist.offers) {
      throw AssignmentErrors.serviceNotOffered();
    }
  }

  private async insert(
    tx: SqlExecutor,
    actor: AuthenticatedUser,
    values: {
      patientId: string;
      therapistProfileId: string;
      serviceId: string | null;
      role: AssignmentRole;
      startsOn: string | null;
    },
  ): Promise<string> {
    const duplicate = await tx.query<{ found: boolean }>(
      `select exists (select 1 from therapist_assignments
                       where patient_id = $1 and therapist_profile_id = $2 and service_id is not distinct from $3
                         and status = 'active') as found`,
      [values.patientId, values.therapistProfileId, values.serviceId],
    );
    if (duplicate.rows[0]?.found === true) {
      throw AssignmentErrors.duplicate();
    }
    const { rows } = await tx.query<{ id: string }>(
      `insert into therapist_assignments (patient_id, therapist_profile_id, service_id, assignment_role, starts_on, assigned_by)
       values ($1, $2, $3, $4, coalesce($5::date, clinic_today()), $6)
       returning id`,
      [values.patientId, values.therapistProfileId, values.serviceId, values.role, values.startsOn, actor.id],
    );
    return rows[0]!.id;
  }

  /** Ends today, or on its start day when it has not started yet (ends_on ≥ starts_on). */
  private async close(
    tx: SqlExecutor,
    actor: AuthenticatedUser,
    assignment: LockedAssignment,
    reason: string,
  ): Promise<void> {
    await tx.query(
      `update therapist_assignments
          set status = 'ended', ends_on = greatest(clinic_today(), starts_on), ended_by = $2, end_reason = $3
        where id = $1`,
      [assignment.id, actor.id, reason],
    );
  }
}
