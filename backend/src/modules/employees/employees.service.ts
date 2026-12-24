import { Inject, Injectable } from '@nestjs/common';
import { type AuthenticatedUser } from '../../core/auth/authenticated-user';
import { type AuditOrigin, AuditService } from '../../core/audit/audit.service';
import { DATABASE, type Database, type SqlExecutor } from '../../core/database/database';
import { UnitOfWork } from '../../core/database/unit-of-work';
import { AppError } from '../../core/errors/problem-details';
import { staleVersion } from '../../core/http/if-match';
import { decodeKeyCursor, DEFAULT_PAGE_SIZE, keyPageOf } from '../../core/http/pagination';
import { AccountStatusErrors, AccountStatusService } from '../users/account-status.service';
import {
  type CreateCredentialDto,
  type CreateEmployeeDto,
  type EmployeeDto,
  type EmployeeListQueryDto,
  type EmployeePageDto,
  type SetEmployeeServicesDto,
  type SetEmploymentDto,
  type UpdateCredentialDto,
  type UpdateEmployeeDto,
} from './employees.dto';
import {
  EMPLOYEE_FROM,
  EMPLOYEE_SUMMARY_COLUMNS,
  type EmployeeSummaryRow,
  employeeDetail,
  likeTerm,
  parameters,
  toEmployeeSummary,
} from './employee-queries';

export const EmployeeErrors = {
  notFound: () => new AppError(404, 'not_found', 'The requested resource was not found.'),
  noChange: () =>
    new AppError(422, 'validation_failed', 'Some of the information is not valid.', undefined, [
      { field: 'body', message: 'name at least one field to change' },
    ]),
  unknownBranch: () =>
    new AppError(422, 'invalid_reference', 'A record this request refers to does not exist.', undefined, [
      { field: 'branchCode', message: 'branchCode does not name an active branch' },
    ]),
  branchNeeded: () =>
    new AppError(422, 'missing_value', 'A required value is missing.', undefined, [
      { field: 'branchCode', message: 'the clinic has several branches: name one' },
    ]),
  staysClinical: () =>
    new AppError(
      422,
      'rule_violated',
      'A clinical employee stays clinical: their clinical records refer to them.',
    ),
  notTherapist: () =>
    new AppError(
      422,
      'rule_violated',
      'Specialisations and consultation modes belong to therapist profiles.',
    ),
  unknownServices: () =>
    new AppError(422, 'invalid_reference', 'A record this request refers to does not exist.', undefined, [
      { field: 'serviceCodes', message: 'every code must name an active service' },
    ]),
  clinicalServiceForNonClinical: () =>
    new AppError(422, 'rule_violated', 'Clinical services can only be offered by clinical staff.'),
  inactive: () => new AppError(409, 'employee_inactive', 'This employee is no longer active.'),
  accountBlocked: () =>
    new AppError(409, 'conflict', 'This employee\u2019s account is suspended or deactivated.'),
  notPublished: () =>
    new AppError(
      409,
      'invalid_status_change',
      'This change is not allowed in the record\u2019s current state.',
    ),
  noAccount: () => new AppError(409, 'conflict', 'This employee has no account yet.'),
  superAdminAccount: () =>
    new AppError(
      403,
      'approval_required',
      'An account holding the super administrator role is suspended by security administration.',
    ),
} as const;

interface LockedEmployee {
  id: string;
  user_id: string | null;
  is_clinical: boolean;
  employment_status: string;
  directory_visible: boolean;
  version: number;
}

const CREDENTIAL_FIELDS = {
  type: 'credential_type',
  title: 'title',
  issuingBody: 'issuing_body',
  credentialNumber: 'credential_number',
  validUntil: 'valid_until',
} as const;

/**
 * Employee administration (ADM-04, employees.manage). Profile, account, invitation, employment,
 * credentials, clinical access and directory publication are separate: no action here changes
 * another, and nothing here grants clinical access (only the clinical director does).
 */
@Injectable()
export class EmployeesService {
  constructor(
    @Inject(DATABASE) private readonly db: Database,
    private readonly unitOfWork: UnitOfWork,
    private readonly audit: AuditService,
    private readonly accounts: AccountStatusService,
  ) {}

  async list(query: EmployeeListQueryDto): Promise<EmployeePageDto> {
    const limit = query.limit ?? DEFAULT_PAGE_SIZE;
    const cursor = decodeKeyCursor(query.cursor);
    const { values, p } = parameters();
    const where: string[] = [];
    if (query.q) {
      const term = p(likeTerm(query.q));
      where.push(
        `(ep.full_name ilike '%' || ${term} || '%' or ep.employee_code ilike '%' || ${term} || '%')`,
      );
    }
    if (query.category) {
      where.push(`ep.directory_category = ${p(query.category)}`);
    }
    if (query.employmentStatus) {
      where.push(`ep.employment_status = ${p(query.employmentStatus)}`);
    }
    if (query.isClinical !== undefined) {
      where.push(`ep.is_clinical = ${p(query.isClinical)}`);
    }
    if (query.published !== undefined) {
      where.push(`ep.directory_visible = ${p(query.published)}`);
    }
    if (query.serviceCode) {
      where.push(`exists (select 1 from employee_services es join services s on s.id = es.service_id
                          where es.employee_profile_id = ep.id and es.is_active and s.code = ${p(query.serviceCode)})`);
    }
    if (cursor) {
      where.push(`(lower(ep.full_name), ep.id) > (${p(cursor.key)}, ${p(cursor.id)}::uuid)`);
    }
    const { rows } = await this.db.query<EmployeeSummaryRow>(
      `select ${EMPLOYEE_SUMMARY_COLUMNS} ${EMPLOYEE_FROM}
        ${where.length > 0 ? `where ${where.join(' and ')}` : ''}
        order by lower(ep.full_name), ep.id
        limit ${p(limit + 1)}`,
      values,
    );
    const page = keyPageOf(rows, limit);
    return { items: page.rows.map(toEmployeeSummary), nextCursor: page.nextCursor };
  }

  async get(id: string): Promise<EmployeeDto> {
    const employee = await employeeDetail(this.db, id);
    if (!employee) {
      throw EmployeeErrors.notFound();
    }
    return employee;
  }

  async create(actor: AuthenticatedUser, origin: AuditOrigin, body: CreateEmployeeDto): Promise<EmployeeDto> {
    return this.unitOfWork.run(actor.id, async (tx) => {
      const branchId = await this.branch(tx, body.branchCode);
      const { rows } = await tx.query<{ id: string }>(
        `insert into employee_profiles (branch_id, employee_code, full_name, designation, directory_category, is_clinical,
                                        work_email, work_phone_e164, joined_on, consultation_languages, bio,
                                        experience_years)
         values ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12)
         returning id`,
        [
          branchId,
          body.employeeCode ?? null,
          body.fullName,
          body.designation,
          body.category,
          body.isClinical,
          body.workEmail ?? null,
          body.workPhoneE164 ?? null,
          body.joinedOn ?? null,
          body.languages,
          body.bio ?? null,
          body.experienceYears ?? null,
        ],
      );
      const id = rows[0]!.id;
      if (body.isClinical) {
        await tx.query('insert into therapist_profiles (employee_profile_id) values ($1)', [id]);
      }
      await this.audit.record(tx, origin, {
        action: 'employee.create',
        outcome: 'success',
        entityType: 'employee_profile',
        entityId: id,
        details: { category: body.category, isClinical: body.isClinical },
      });
      return (await employeeDetail(tx, id))!;
    });
  }

  async update(
    actor: AuthenticatedUser,
    origin: AuditOrigin,
    id: string,
    version: number,
    body: UpdateEmployeeDto,
  ): Promise<EmployeeDto> {
    const changed = Object.keys(body).filter((key) => body[key as keyof UpdateEmployeeDto] !== undefined);
    if (changed.length === 0) {
      throw EmployeeErrors.noChange();
    }
    return this.unitOfWork.run(actor.id, async (tx) => {
      const employee = await this.lock(tx, id);
      if (employee.version !== version) {
        throw staleVersion();
      }
      if (employee.is_clinical && body.isClinical === false) {
        throw EmployeeErrors.staysClinical();
      }
      const columns: Record<string, unknown> = {};
      const set = (column: string, value: unknown) => {
        if (value !== undefined) {
          columns[column] = value;
        }
      };
      set('full_name', body.fullName);
      set('designation', body.designation);
      set('directory_category', body.category);
      set('is_clinical', body.isClinical);
      set('employee_code', body.employeeCode);
      set('work_email', body.workEmail);
      set('work_phone_e164', body.workPhoneE164);
      set('joined_on', body.joinedOn);
      set('consultation_languages', body.languages);
      set('bio', body.bio);
      set('experience_years', body.experienceYears);
      if (Object.keys(columns).length > 0) {
        const { values, p } = parameters();
        const assignments = Object.entries(columns).map(([column, value]) => `${column} = ${p(value)}`);
        await tx.query(`update employee_profiles set ${assignments.join(', ')} where id = ${p(id)}`, values);
      }
      if (body.isClinical === true && !employee.is_clinical) {
        await this.ensureTherapistProfile(tx, employee);
      }
      if (body.specializations !== undefined || body.consultationModes !== undefined) {
        const { values, p } = parameters();
        const assignments = [
          ...(body.specializations !== undefined ? [`specializations = ${p(body.specializations)}`] : []),
          ...(body.consultationModes !== undefined
            ? [`consultation_modes = ${p(body.consultationModes)}`]
            : []),
        ];
        const updated = await tx.query(
          `update therapist_profiles set ${assignments.join(', ')} where employee_profile_id = ${p(id)}`,
          values,
        );
        if (updated.affectedRows === 0) {
          throw EmployeeErrors.notTherapist();
        }
      }
      await this.audit.record(tx, origin, {
        action: 'employee.update',
        outcome: 'success',
        entityType: 'employee_profile',
        entityId: id,
        details: { fields: changed.sort().join(',') },
      });
      return (await employeeDetail(tx, id))!;
    });
  }

  async setEmployment(
    actor: AuthenticatedUser,
    origin: AuditOrigin,
    id: string,
    body: SetEmploymentDto,
  ): Promise<EmployeeDto> {
    return this.unitOfWork.run(actor.id, async (tx) => {
      const employee = await this.lock(tx, id);
      await tx.query(
        `update employee_profiles
            set employment_status = $2,
                left_on = case when $2 = 'inactive' then coalesce($3::date, clinic_today()) else null end
          where id = $1`,
        [id, body.status, body.leftOn ?? null],
      );
      await this.audit.record(tx, origin, {
        action: 'employee.employment',
        outcome: 'success',
        entityType: 'employee_profile',
        entityId: id,
        details: { from: employee.employment_status, to: body.status },
      });
      return (await employeeDetail(tx, id))!;
    });
  }

  async setServices(
    actor: AuthenticatedUser,
    origin: AuditOrigin,
    id: string,
    body: SetEmployeeServicesDto,
  ): Promise<EmployeeDto> {
    return this.unitOfWork.run(actor.id, async (tx) => {
      const employee = await this.lock(tx, id);
      const { rows: services } = await tx.query<{ id: string; is_clinical: boolean }>(
        'select id, is_clinical from services where code = any($1::text[]) and is_active',
        [body.serviceCodes],
      );
      if (services.length !== body.serviceCodes.length) {
        throw EmployeeErrors.unknownServices();
      }
      if (!employee.is_clinical && services.some((service) => service.is_clinical)) {
        throw EmployeeErrors.clinicalServiceForNonClinical();
      }
      const serviceIds = services.map((service) => service.id);
      await tx.query(
        `insert into employee_services (employee_profile_id, service_id)
         select $1, unnest($2::uuid[])
         on conflict (employee_profile_id, service_id) do update set is_active = true`,
        [id, serviceIds],
      );
      await tx.query(
        `update employee_services set is_active = false
          where employee_profile_id = $1 and is_active and not (service_id = any($2::uuid[]))`,
        [id, serviceIds],
      );
      await this.audit.record(tx, origin, {
        action: 'employee.services',
        outcome: 'success',
        entityType: 'employee_profile',
        entityId: id,
        details: { serviceCount: serviceIds.length },
      });
      return (await employeeDetail(tx, id))!;
    });
  }

  async addCredential(
    actor: AuthenticatedUser,
    origin: AuditOrigin,
    id: string,
    body: CreateCredentialDto,
  ): Promise<EmployeeDto> {
    return this.unitOfWork.run(actor.id, async (tx) => {
      await this.lock(tx, id);
      const { rows } = await tx.query<{ id: string }>(
        `insert into employee_credentials (employee_profile_id, credential_type, title, issuing_body,
                                           credential_number, valid_until)
         values ($1, $2, $3, $4, $5, $6) returning id`,
        [
          id,
          body.type,
          body.title,
          body.issuingBody ?? null,
          body.credentialNumber ?? null,
          body.validUntil ?? null,
        ],
      );
      await this.audit.record(tx, origin, {
        action: 'credential.create',
        outcome: 'success',
        entityType: 'employee_credential',
        entityId: rows[0]!.id,
        details: { employeeProfileId: id, type: body.type },
      });
      return (await employeeDetail(tx, id))!;
    });
  }

  /** Any change makes the credential unverified again and takes it out of the directory. */
  async updateCredential(
    actor: AuthenticatedUser,
    origin: AuditOrigin,
    id: string,
    credentialId: string,
    body: UpdateCredentialDto,
  ): Promise<EmployeeDto> {
    const changed = (Object.keys(CREDENTIAL_FIELDS) as (keyof typeof CREDENTIAL_FIELDS)[]).filter(
      (key) => body[key] !== undefined,
    );
    if (changed.length === 0) {
      throw EmployeeErrors.noChange();
    }
    return this.unitOfWork.run(actor.id, async (tx) => {
      await this.lock(tx, id);
      const { values, p } = parameters();
      const assignments = changed.map((key) => `${CREDENTIAL_FIELDS[key]} = ${p(body[key])}`);
      const updated = await tx.query(
        `update employee_credentials
            set ${assignments.join(', ')}, verification_status = 'unverified', verified_by = null, verified_at = null,
                show_in_directory = false
          where id = ${p(credentialId)} and employee_profile_id = ${p(id)}`,
        values,
      );
      if (updated.affectedRows === 0) {
        throw EmployeeErrors.notFound();
      }
      await this.audit.record(tx, origin, {
        action: 'credential.update',
        outcome: 'success',
        entityType: 'employee_credential',
        entityId: credentialId,
        details: { employeeProfileId: id, fields: changed.sort().join(',') },
      });
      return (await employeeDetail(tx, id))!;
    });
  }

  async decideCredential(
    actor: AuthenticatedUser,
    origin: AuditOrigin,
    id: string,
    credentialId: string,
    decision: { verified: true; showInDirectory: boolean } | { verified: false },
  ): Promise<EmployeeDto> {
    return this.unitOfWork.run(actor.id, async (tx) => {
      await this.lock(tx, id);
      const updated = decision.verified
        ? await tx.query(
            `update employee_credentials
                set verification_status = 'verified', verified_by = $3, verified_at = now(), show_in_directory = $4
              where id = $1 and employee_profile_id = $2`,
            [credentialId, id, actor.id, decision.showInDirectory],
          )
        : await tx.query(
            `update employee_credentials
                set verification_status = 'rejected', verified_by = null, verified_at = null, show_in_directory = false
              where id = $1 and employee_profile_id = $2`,
            [credentialId, id],
          );
      if (updated.affectedRows === 0) {
        throw EmployeeErrors.notFound();
      }
      await this.audit.record(tx, origin, {
        action: decision.verified ? 'credential.verify' : 'credential.reject',
        outcome: 'success',
        entityType: 'employee_credential',
        entityId: credentialId,
        details: decision.verified
          ? { employeeProfileId: id, showInDirectory: decision.showInDirectory }
          : { employeeProfileId: id },
      });
      return (await employeeDetail(tx, id))!;
    });
  }

  /** Publishing is the admin's approval of what the profile shows; it can be given again later. */
  async publish(
    actor: AuthenticatedUser,
    origin: AuditOrigin,
    id: string,
    publish: boolean,
  ): Promise<EmployeeDto> {
    return this.unitOfWork.run(actor.id, async (tx) => {
      const employee = await this.lock(tx, id);
      if (publish) {
        if (employee.employment_status === 'inactive') {
          throw EmployeeErrors.inactive();
        }
        if (employee.user_id) {
          const { rows } = await tx.query<{ status: string }>('select status from users where id = $1', [
            employee.user_id,
          ]);
          if (rows[0]?.status !== 'active') {
            throw EmployeeErrors.accountBlocked();
          }
        }
        await tx.query(
          `update employee_profiles
              set directory_visible = true, directory_approved_by = $2, directory_approved_at = now()
            where id = $1`,
          [id, actor.id],
        );
      } else {
        if (!employee.directory_visible) {
          throw EmployeeErrors.notPublished();
        }
        await tx.query('update employee_profiles set directory_visible = false where id = $1', [id]);
      }
      await this.audit.record(tx, origin, {
        action: publish ? 'directory.publish' : 'directory.unpublish',
        outcome: 'success',
        entityType: 'employee_profile',
        entityId: id,
      });
      return (await employeeDetail(tx, id))!;
    });
  }

  /** Suspends or reactivates the employee's account (employees.manage, step-up). */
  async changeAccount(
    actor: AuthenticatedUser,
    origin: AuditOrigin,
    id: string,
    action: 'suspend' | 'reactivate',
  ): Promise<EmployeeDto> {
    return this.unitOfWork.run(actor.id, async (tx) => {
      const employee = await this.lock(tx, id);
      if (!employee.user_id) {
        throw EmployeeErrors.noAccount();
      }
      const target = await this.accounts.lock(tx, employee.user_id);
      if (!target) {
        throw AccountStatusErrors.notFound();
      }
      if (target.id !== actor.id && !actor.permissions.has('users.manage_security')) {
        const { rows } = await tx.query<{ holds: boolean }>(
          `select exists (select 1 from user_roles ur join roles r on r.id = ur.role_id
                           where ur.user_id = $1 and r.key = 'super_admin') as holds`,
          [target.id],
        );
        if (rows[0]?.holds === true) {
          throw EmployeeErrors.superAdminAccount();
        }
      }
      await this.accounts.change(tx, actor, origin, target, action);
      return (await employeeDetail(tx, id))!;
    });
  }

  private async lock(tx: SqlExecutor, id: string): Promise<LockedEmployee> {
    const { rows } = await tx.query<LockedEmployee>(
      `select id, user_id, is_clinical, employment_status, directory_visible, version
         from employee_profiles where id = $1 for update`,
      [id],
    );
    const employee = rows[0];
    if (!employee) {
      throw EmployeeErrors.notFound();
    }
    return employee;
  }

  /** A therapist profile without clinical access, when the account (if any) is a therapist's. */
  private async ensureTherapistProfile(tx: SqlExecutor, employee: LockedEmployee): Promise<void> {
    await tx.query(
      `insert into therapist_profiles (employee_profile_id)
       select ep.id from employee_profiles ep left join users u on u.id = ep.user_id
        where ep.id = $1 and (ep.user_id is null or u.account_type = 'therapist')
          and not exists (select 1 from therapist_profiles tp where tp.employee_profile_id = ep.id)`,
      [employee.id],
    );
  }

  private async branch(tx: SqlExecutor, code: string | undefined): Promise<string> {
    const { rows } = await tx.query<{ id: string }>(
      code
        ? 'select id from clinic_branches where code = $1 and is_active'
        : 'select id from clinic_branches where is_active order by code limit 2',
      code ? [code] : [],
    );
    if (code) {
      if (!rows[0]) {
        throw EmployeeErrors.unknownBranch();
      }
      return rows[0].id;
    }
    if (rows.length !== 1) {
      throw rows.length === 0 ? EmployeeErrors.unknownBranch() : EmployeeErrors.branchNeeded();
    }
    return rows[0]!.id;
  }
}
