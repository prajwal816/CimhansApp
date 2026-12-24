import { Inject, Injectable } from '@nestjs/common';
import { type AuthenticatedUser } from '../../core/auth/authenticated-user';
import { type AuditOrigin, AuditService } from '../../core/audit/audit.service';
import { DATABASE, type Database, type SqlExecutor } from '../../core/database/database';
import { likeTerm, parameters } from '../../core/database/sql-parameters';
import { UnitOfWork } from '../../core/database/unit-of-work';
import { AppError, type FieldError } from '../../core/errors/problem-details';
import { staleVersion } from '../../core/http/if-match';
import { type ConsultationMode, type ServiceDivision } from '../clinic/clinic.dto';
import {
  type AdminServiceDto,
  type AdminServiceListDto,
  type AdminServiceQueryDto,
  type CreateServiceDto,
  type UpdateServiceDto,
} from './clinic-admin.dto';

export const ServiceErrors = {
  notFound: () => new AppError(404, 'not_found', 'The requested resource was not found.'),
  noChange: () =>
    new AppError(422, 'validation_failed', 'Some of the information is not valid.', undefined, [
      { field: 'body', message: 'name at least one field to change' },
    ]),
  duplicate: (field: 'code' | 'name') =>
    new AppError(409, 'already_exists', 'A record with these details already exists.', undefined, [
      { field, message: `another service has this ${field}` },
    ]),
  booking: (fieldErrors: FieldError[]) =>
    new AppError(
      422,
      'rule_violated',
      'Parent booking needs an active clinical service with a duration.',
      undefined,
      fieldErrors,
    ),
};

interface ServiceRow {
  id: string;
  version: number;
  code: string;
  division: string;
  name: string;
  description: string | null;
  is_clinical: boolean;
  is_active: boolean;
  consultation_modes: string[];
  default_duration_minutes: number | null;
  fee_paise: number | null;
  bookable_by_parent: boolean;
  bookable_for_prospective: boolean;
  sort_order: number;
  offered_by: number;
  active_assignments: number;
}

const SERVICE_COLUMNS = `
  s.id, s.version, s.code, s.division, s.name, s.description, s.is_clinical, s.is_active,
  s.consultation_modes, s.default_duration_minutes, s.fee_paise, s.bookable_by_parent,
  s.bookable_for_prospective, s.sort_order,
  (select count(*)::int
     from employee_services es
     join employee_profiles ep on ep.id = es.employee_profile_id
    where es.service_id = s.id and es.is_active and ep.employment_status <> 'inactive') as offered_by,
  (select count(*)::int
     from therapist_assignments ta
    where ta.service_id = s.id and ta.status = 'active') as active_assignments`;

const ORDER = 'order by s.sort_order, s.name, s.id';

/** The settings that decide whether parents may book a service, after a change is applied. */
interface BookingState {
  isClinical: boolean;
  isActive: boolean;
  defaultDurationMinutes: number | null;
  bookableByParent: boolean;
  bookableForProspective: boolean;
}

const readyForParentBooking = (state: Omit<BookingState, 'bookableByParent' | 'bookableForProspective'>) =>
  state.isClinical && state.isActive && state.defaultDurationMinutes !== null;

/**
 * A service only becomes bookable by an explicit flag, and only once it is configured: clinical,
 * active and with a duration (the database checks the duration and clinical parts too). Turning
 * a service off or clearing its duration therefore needs the booking flags off in the same change,
 * so a later edit never makes it bookable again by accident.
 */
function checkBooking(state: BookingState): void {
  const errors: FieldError[] = [];
  if (state.bookableByParent) {
    if (!state.isClinical) {
      errors.push({ field: 'bookableByParent', message: 'only clinical services can be booked' });
    }
    if (!state.isActive) {
      errors.push({ field: 'bookableByParent', message: 'parent booking needs an active service' });
    }
    if (state.defaultDurationMinutes === null) {
      errors.push({ field: 'defaultDurationMinutes', message: 'parent booking needs a duration' });
    }
  }
  if (state.bookableForProspective && !state.bookableByParent) {
    errors.push({ field: 'bookableForProspective', message: 'needs parent booking' });
  }
  if (errors.length > 0) {
    throw ServiceErrors.booking(errors);
  }
}

function toService(row: ServiceRow): AdminServiceDto {
  return {
    id: row.id,
    version: row.version,
    code: row.code,
    division: row.division as ServiceDivision,
    name: row.name,
    description: row.description,
    isClinical: row.is_clinical,
    isActive: row.is_active,
    consultationModes: row.consultation_modes as ConsultationMode[],
    defaultDurationMinutes: row.default_duration_minutes,
    feePaise: row.fee_paise,
    bookableByParent: row.bookable_by_parent,
    bookableForProspective: row.bookable_for_prospective,
    sortOrder: row.sort_order,
    offeredBy: row.offered_by,
    activeAssignments: row.active_assignments,
    readyForParentBooking: readyForParentBooking({
      isClinical: row.is_clinical,
      isActive: row.is_active,
      defaultDurationMinutes: row.default_duration_minutes,
    }),
  };
}

/**
 * The service catalogue as CIMHANS configures it (ADM-07, services.manage). Durations, fees and
 * booking flags start empty and are set only here (D5); nothing is filled in on the clinic's
 * behalf. Code and clinical status are fixed at creation: appointments and assignments refer to them.
 */
@Injectable()
export class ServiceCatalogueService {
  constructor(
    @Inject(DATABASE) private readonly db: Database,
    private readonly unitOfWork: UnitOfWork,
    private readonly audit: AuditService,
  ) {}

  async list(query: AdminServiceQueryDto): Promise<AdminServiceListDto> {
    const { values, p } = parameters();
    const where: string[] = [];
    if (query.division !== undefined) {
      where.push(`s.division = ${p(query.division)}`);
    }
    if (query.isActive !== undefined) {
      where.push(`s.is_active = ${p(query.isActive)}`);
    }
    if (query.q) {
      const term = p(likeTerm(query.q));
      where.push(`(s.name ilike '%' || ${term} || '%' or s.code ilike '%' || ${term} || '%')`);
    }
    const { rows } = await this.db.query<ServiceRow>(
      `select ${SERVICE_COLUMNS} from services s ${where.length ? `where ${where.join(' and ')}` : ''} ${ORDER}`,
      values,
    );
    return { items: rows.map(toService) };
  }

  async get(id: string): Promise<AdminServiceDto> {
    const service = await this.detail(this.db, id);
    if (!service) {
      throw ServiceErrors.notFound();
    }
    return service;
  }

  async create(
    actor: AuthenticatedUser,
    origin: AuditOrigin,
    body: CreateServiceDto,
  ): Promise<AdminServiceDto> {
    const state: BookingState = {
      isClinical: body.isClinical,
      isActive: body.isActive ?? true,
      defaultDurationMinutes: body.defaultDurationMinutes ?? null,
      bookableByParent: body.bookableByParent ?? false,
      bookableForProspective: body.bookableForProspective ?? false,
    };
    checkBooking(state);
    return this.unitOfWork.run(actor.id, async (tx) => {
      const { rows: taken } = await tx.query<{ code: string }>(
        'select code from services where code = $1 or lower(btrim(name)) = lower($2) limit 1',
        [body.code, body.name],
      );
      if (taken[0]) {
        throw ServiceErrors.duplicate(taken[0].code === body.code ? 'code' : 'name');
      }
      const { rows } = await tx.query<{ id: string }>(
        `insert into services (code, division, name, description, is_clinical, is_active, consultation_modes,
                               default_duration_minutes, fee_paise, sort_order, bookable_by_parent,
                               bookable_for_prospective)
         values ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12)
         returning id`,
        [
          body.code,
          body.division,
          body.name,
          body.description ?? null,
          state.isClinical,
          state.isActive,
          body.consultationModes ?? ['in_person'],
          state.defaultDurationMinutes,
          body.feePaise ?? null,
          body.sortOrder ?? 0,
          state.bookableByParent,
          state.bookableForProspective,
        ],
      );
      const id = rows[0]!.id;
      await this.audit.record(tx, origin, {
        action: 'service.create',
        outcome: 'success',
        entityType: 'service',
        entityId: id,
        details: { code: body.code, isClinical: state.isClinical, bookableByParent: state.bookableByParent },
      });
      return (await this.detail(tx, id))!;
    });
  }

  async update(
    actor: AuthenticatedUser,
    origin: AuditOrigin,
    id: string,
    version: number,
    body: UpdateServiceDto,
  ): Promise<AdminServiceDto> {
    const changed = Object.keys(body).filter((key) => body[key as keyof UpdateServiceDto] !== undefined);
    if (changed.length === 0) {
      throw ServiceErrors.noChange();
    }
    return this.unitOfWork.run(actor.id, async (tx) => {
      const { rows } = await tx.query<{
        version: number;
        is_clinical: boolean;
        is_active: boolean;
        default_duration_minutes: number | null;
        bookable_by_parent: boolean;
        bookable_for_prospective: boolean;
      }>(
        `select version, is_clinical, is_active, default_duration_minutes, bookable_by_parent,
                bookable_for_prospective
           from services where id = $1 for update`,
        [id],
      );
      const current = rows[0];
      if (!current) {
        throw ServiceErrors.notFound();
      }
      if (current.version !== version) {
        throw staleVersion();
      }
      checkBooking({
        isClinical: current.is_clinical,
        isActive: body.isActive ?? current.is_active,
        defaultDurationMinutes:
          body.defaultDurationMinutes === undefined
            ? current.default_duration_minutes
            : body.defaultDurationMinutes,
        bookableByParent: body.bookableByParent ?? current.bookable_by_parent,
        bookableForProspective: body.bookableForProspective ?? current.bookable_for_prospective,
      });
      if (body.name !== undefined) {
        const { rows: taken } = await tx.query(
          'select 1 from services where lower(btrim(name)) = lower($1) and id <> $2 limit 1',
          [body.name, id],
        );
        if (taken[0]) {
          throw ServiceErrors.duplicate('name');
        }
      }
      const columns: Record<string, unknown> = {};
      const set = (column: string, value: unknown) => {
        if (value !== undefined) {
          columns[column] = value;
        }
      };
      set('division', body.division);
      set('name', body.name);
      set('description', body.description);
      set('consultation_modes', body.consultationModes);
      set('default_duration_minutes', body.defaultDurationMinutes);
      set('fee_paise', body.feePaise);
      set('is_active', body.isActive);
      set('sort_order', body.sortOrder);
      set('bookable_by_parent', body.bookableByParent);
      set('bookable_for_prospective', body.bookableForProspective);
      const { values, p } = parameters();
      const assignments = Object.entries(columns).map(([column, value]) => `${column} = ${p(value)}`);
      await tx.query(`update services set ${assignments.join(', ')} where id = ${p(id)}`, values);
      await this.audit.record(tx, origin, {
        action: 'service.update',
        outcome: 'success',
        entityType: 'service',
        entityId: id,
        details: { fields: changed.sort().join(',') },
      });
      return (await this.detail(tx, id))!;
    });
  }

  private async detail(executor: SqlExecutor, id: string): Promise<AdminServiceDto | null> {
    const { rows } = await executor.query<ServiceRow>(
      `select ${SERVICE_COLUMNS} from services s where s.id = $1`,
      [id],
    );
    return rows[0] ? toService(rows[0]) : null;
  }
}
