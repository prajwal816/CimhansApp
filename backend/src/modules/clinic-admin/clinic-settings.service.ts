import { Inject, Injectable } from '@nestjs/common';
import { type AuthenticatedUser } from '../../core/auth/authenticated-user';
import { type AuditOrigin, AuditService } from '../../core/audit/audit.service';
import { DATABASE, type Database, type SqlExecutor } from '../../core/database/database';
import { clinicSettings, invalidSetting } from '../../core/database/settings';
import { parameters } from '../../core/database/sql-parameters';
import { UnitOfWork } from '../../core/database/unit-of-work';
import { AppError, type FieldError } from '../../core/errors/problem-details';
import { staleVersion } from '../../core/http/if-match';
import { LANGUAGES, type Language } from '../consents/consents.dto';
import { BranchErrors } from '../clinic/branches';
import { CONSULTATION_MODES, type ConsultationMode } from '../clinic/clinic.dto';
import {
  type AdminBranchDto,
  type ClinicSettingsDto,
  type CreateHolidayDto,
  type HolidayDto,
  type HolidayListDto,
  type HolidayQueryDto,
  type SetBranchHoursDto,
  type UpdateBranchDto,
  type UpdateClinicSettingsDto,
} from './clinic-admin.dto';

export const SettingsErrors = {
  notFound: () => new AppError(404, 'not_found', 'The requested resource was not found.'),
  noChange: () =>
    new AppError(422, 'validation_failed', 'Some of the information is not valid.', undefined, [
      { field: 'body', message: 'name at least one field to change' },
    ]),
  invalid: (fieldErrors: FieldError[]) =>
    new AppError(422, 'validation_failed', 'Some of the information is not valid.', undefined, fieldErrors),
  lastBranch: () => new AppError(409, 'conflict', 'The clinic needs at least one active branch.'),
  holidayExists: () =>
    new AppError(409, 'already_exists', 'A record with these details already exists.', undefined, [
      { field: 'date', message: 'this date is already a holiday for the branch' },
    ]),
  pastHoliday: () => new AppError(409, 'conflict', 'Past holidays are kept as a record.'),
};

/** The clinic settings this screen edits, by API field. Confirmation flags are not among them (D15). */
const EDITABLE_KEYS = {
  name: 'clinic.name',
  website: 'clinic.website',
  consultationModes: 'clinic.consultation_modes',
  languages: 'clinic.languages',
} as const satisfies Partial<Record<keyof UpdateClinicSettingsDto, string>>;

const READ_KEYS = [...Object.values(EDITABLE_KEYS), 'clinic.details_confirmed', 'support.details_confirmed'];

type Settings = ReadonlyMap<string, unknown>;

function optionalText(settings: Settings, key: string): string | null {
  const value = settings.get(key);
  if (value === undefined || value === null) {
    return null;
  }
  if (typeof value !== 'string') {
    throw invalidSetting(key);
  }
  return value;
}

function choices<T extends string>(settings: Settings, key: string, allowed: readonly T[]): T[] {
  const value = settings.get(key);
  if (value === undefined) {
    return [];
  }
  if (!Array.isArray(value) || !value.every((item) => allowed.includes(item as T))) {
    throw invalidSetting(key);
  }
  return value as T[];
}

function confirmed(settings: Settings, key: string): boolean {
  const value = settings.get(key);
  if (value !== undefined && typeof value !== 'boolean') {
    throw invalidSetting(key);
  }
  return value === true;
}

interface BranchRow {
  id: string;
  version: number;
  code: string;
  name: string;
  address_line1: string | null;
  address_line2: string | null;
  city: string | null;
  state: string | null;
  postal_code: string | null;
  country_code: string;
  timezone: string;
  phone_e164: string | null;
  email: string | null;
  is_active: boolean;
}

const BRANCH_COLUMNS = `b.id, b.version, b.code, b.name, b.address_line1, b.address_line2, b.city, b.state,
  b.postal_code, b.country_code, b.timezone, b.phone_e164, b.email, b.is_active`;

interface HolidayRow {
  id: string;
  date: string;
  name: string;
  branch_code: string | null;
}

const HOLIDAY_COLUMNS = 'h.id, h.holiday_date::text as date, h.name, b.code as branch_code';

const toHoliday = (row: HolidayRow): HolidayDto => ({
  id: row.id,
  date: row.date,
  name: row.name,
  branchCode: row.branch_code,
});

const minutesOf = (time: string) => Number(time.slice(0, 2)) * 60 + Number(time.slice(3, 5));

/**
 * Clinic settings (ADM-15, settings.manage): the clinic's name, website, consultation modes and
 * languages, its branches with opening hours, and holidays. Edits never mark the details as
 * confirmed: that flag records CIMHANS's sign-off (D15) and stays as it is. Opening hours are
 * the clinic's hours, never therapist availability; slots and booking rules belong to M05.
 */
@Injectable()
export class ClinicSettingsService {
  constructor(
    @Inject(DATABASE) private readonly db: Database,
    private readonly unitOfWork: UnitOfWork,
    private readonly audit: AuditService,
  ) {}

  async get(): Promise<ClinicSettingsDto> {
    return this.read(this.db);
  }

  async update(
    actor: AuthenticatedUser,
    origin: AuditOrigin,
    body: UpdateClinicSettingsDto,
  ): Promise<ClinicSettingsDto> {
    const changes = (Object.keys(EDITABLE_KEYS) as (keyof typeof EDITABLE_KEYS)[])
      .filter((field) => body[field] !== undefined)
      .map((field) => [EDITABLE_KEYS[field], body[field]] as const);
    if (changes.length === 0) {
      throw SettingsErrors.noChange();
    }
    return this.unitOfWork.run(actor.id, async (tx) => {
      for (const [key, value] of changes) {
        await tx.query(
          `insert into system_settings (branch_id, key, value, updated_by)
           values (null, $1, $2::jsonb, $3)
           on conflict (branch_id, key) do update set value = excluded.value, updated_by = excluded.updated_by`,
          [key, JSON.stringify(value), actor.id],
        );
      }
      await this.audit.record(tx, origin, {
        action: 'settings.update',
        outcome: 'success',
        entityType: 'system_setting',
        details: { keys: changes.map(([key]) => key).join(',') },
      });
      return this.read(tx);
    });
  }

  async updateBranch(
    actor: AuthenticatedUser,
    origin: AuditOrigin,
    id: string,
    version: number,
    body: UpdateBranchDto,
  ): Promise<AdminBranchDto> {
    const changed = Object.keys(body).filter((key) => body[key as keyof UpdateBranchDto] !== undefined);
    if (changed.length === 0) {
      throw SettingsErrors.noChange();
    }
    return this.unitOfWork.run(actor.id, async (tx) => {
      // Every branch, in one order: two deactivations at once cannot both leave the clinic without one.
      const { rows: branches } = await tx.query<{ id: string; version: number; is_active: boolean }>(
        'select id, version, is_active from clinic_branches order by id for update',
      );
      const branch = branches.find((row) => row.id === id);
      if (!branch) {
        throw SettingsErrors.notFound();
      }
      if (branch.version !== version) {
        throw staleVersion();
      }
      if (
        body.isActive === false &&
        branch.is_active &&
        !branches.some((row) => row.id !== id && row.is_active)
      ) {
        throw SettingsErrors.lastBranch();
      }
      const columns: Record<string, unknown> = {};
      const set = (column: string, value: unknown) => {
        if (value !== undefined) {
          columns[column] = value;
        }
      };
      set('name', body.name);
      set('address_line1', body.addressLine1);
      set('address_line2', body.addressLine2);
      set('city', body.city);
      set('state', body.state);
      set('postal_code', body.postalCode);
      set('phone_e164', body.phoneE164);
      set('email', body.email);
      set('is_active', body.isActive);
      const { values, p } = parameters();
      const assignments = Object.entries(columns).map(([column, value]) => `${column} = ${p(value)}`);
      await tx.query(`update clinic_branches set ${assignments.join(', ')} where id = ${p(id)}`, values);
      await this.audit.record(tx, origin, {
        action: 'branch.update',
        outcome: 'success',
        entityType: 'branch',
        entityId: id,
        details: { fields: changed.sort().join(',') },
      });
      return (await this.branches(tx, id))[0]!;
    });
  }

  /** Replaces a branch's opening hours: the days given are open, every other day is closed. */
  async setHours(
    actor: AuthenticatedUser,
    origin: AuditOrigin,
    id: string,
    body: SetBranchHoursDto,
  ): Promise<AdminBranchDto> {
    const errors: FieldError[] = [];
    const seen = new Set<number>();
    body.hours.forEach((entry, index) => {
      if (seen.has(entry.weekday)) {
        errors.push({ field: `hours.${index}.weekday`, message: 'each day appears once' });
      }
      seen.add(entry.weekday);
      if (minutesOf(entry.opensAt) >= minutesOf(entry.closesAt)) {
        errors.push({ field: `hours.${index}.closesAt`, message: 'closesAt must be after opensAt' });
      }
    });
    if (errors.length > 0) {
      throw SettingsErrors.invalid(errors);
    }
    return this.unitOfWork.run(actor.id, async (tx) => {
      const { rows } = await tx.query('select id from clinic_branches where id = $1 for update', [id]);
      if (!rows[0]) {
        throw SettingsErrors.notFound();
      }
      await tx.query('delete from branch_hours where branch_id = $1', [id]);
      for (const entry of [...body.hours].sort((a, b) => a.weekday - b.weekday)) {
        await tx.query(
          'insert into branch_hours (branch_id, weekday, opens_at, closes_at) values ($1, $2, $3::time, $4::time)',
          [id, entry.weekday, entry.opensAt, entry.closesAt],
        );
      }
      await this.audit.record(tx, origin, {
        action: 'branch_hours.update',
        outcome: 'success',
        entityType: 'branch',
        entityId: id,
        details: { openDays: body.hours.length },
      });
      return (await this.branches(tx, id))[0]!;
    });
  }

  async holidays(query: HolidayQueryDto): Promise<HolidayListDto> {
    if (query.from !== undefined && query.to !== undefined && query.to < query.from) {
      throw SettingsErrors.invalid([{ field: 'to', message: 'to must not be before from' }]);
    }
    const { values, p } = parameters();
    const where = [
      `h.holiday_date >= ${query.from === undefined ? 'clinic_today()' : `${p(query.from)}::date`}`,
    ];
    if (query.to !== undefined) {
      where.push(`h.holiday_date <= ${p(query.to)}::date`);
    }
    if (query.branchCode !== undefined) {
      const { rows } = await this.db.query<{ id: string }>('select id from clinic_branches where code = $1', [
        query.branchCode,
      ]);
      if (!rows[0]) {
        throw BranchErrors.unknown();
      }
      where.push(`(h.branch_id is null or h.branch_id = ${p(rows[0].id)})`);
    }
    const { rows } = await this.db.query<HolidayRow>(
      `select ${HOLIDAY_COLUMNS} from clinic_holidays h left join clinic_branches b on b.id = h.branch_id
        where ${where.join(' and ')}
        order by h.holiday_date, b.code nulls first, h.id`,
      values,
    );
    return { items: rows.map(toHoliday) };
  }

  async addHoliday(
    actor: AuthenticatedUser,
    origin: AuditOrigin,
    body: CreateHolidayDto,
  ): Promise<HolidayDto> {
    return this.unitOfWork.run(actor.id, async (tx) => {
      const { rows: past } = await tx.query('select 1 where $1::date < clinic_today()', [body.date]);
      if (past[0]) {
        throw SettingsErrors.invalid([{ field: 'date', message: 'a holiday cannot be added in the past' }]);
      }
      let branchId: string | null = null;
      if (body.branchCode !== undefined) {
        const { rows } = await tx.query<{ id: string }>(
          'select id from clinic_branches where code = $1 and is_active',
          [body.branchCode],
        );
        if (!rows[0]) {
          throw BranchErrors.unknown();
        }
        branchId = rows[0].id;
      }
      const { rows } = await tx.query<{ id: string }>(
        `insert into clinic_holidays (branch_id, holiday_date, name, created_by)
         values ($1, $2::date, $3, $4)
         on conflict (branch_id, holiday_date) do nothing
         returning id`,
        [branchId, body.date, body.name, actor.id],
      );
      if (!rows[0]) {
        throw SettingsErrors.holidayExists();
      }
      await this.audit.record(tx, origin, {
        action: 'holiday.create',
        outcome: 'success',
        entityType: 'holiday',
        entityId: rows[0].id,
        details: { date: body.date, branchCode: body.branchCode ?? null },
      });
      return (await this.holiday(tx, rows[0].id))!;
    });
  }

  async removeHoliday(actor: AuthenticatedUser, origin: AuditOrigin, id: string): Promise<void> {
    await this.unitOfWork.run(actor.id, async (tx) => {
      const { rows } = await tx.query<{ date: string; past: boolean }>(
        `select holiday_date::text as date, holiday_date < clinic_today() as past
           from clinic_holidays where id = $1 for update`,
        [id],
      );
      const holiday = rows[0];
      if (!holiday) {
        throw SettingsErrors.notFound();
      }
      if (holiday.past) {
        throw SettingsErrors.pastHoliday();
      }
      await tx.query('delete from clinic_holidays where id = $1', [id]);
      await this.audit.record(tx, origin, {
        action: 'holiday.delete',
        outcome: 'success',
        entityType: 'holiday',
        entityId: id,
        details: { date: holiday.date },
      });
    });
  }

  private async read(executor: SqlExecutor): Promise<ClinicSettingsDto> {
    const settings = await clinicSettings(executor, READ_KEYS);
    return {
      name: optionalText(settings, 'clinic.name'),
      website: optionalText(settings, 'clinic.website'),
      consultationModes: choices<ConsultationMode>(settings, 'clinic.consultation_modes', CONSULTATION_MODES),
      languages: choices<Language>(settings, 'clinic.languages', LANGUAGES),
      detailsConfirmed: confirmed(settings, 'clinic.details_confirmed'),
      supportDetailsConfirmed: confirmed(settings, 'support.details_confirmed'),
      branches: await this.branches(executor),
    };
  }

  /** Every branch (or one), active ones first, with its open days. */
  private async branches(executor: SqlExecutor, id?: string): Promise<AdminBranchDto[]> {
    const { rows } = await executor.query<BranchRow>(
      `select ${BRANCH_COLUMNS} from clinic_branches b ${id ? 'where b.id = $1' : ''}
        order by b.is_active desc, b.created_at, b.code`,
      id ? [id] : [],
    );
    if (rows.length === 0) {
      return [];
    }
    const { rows: hours } = await executor.query<{
      branch_id: string;
      weekday: number;
      opens_at: string;
      closes_at: string;
    }>(
      `select branch_id, weekday, to_char(opens_at, 'HH24:MI') as opens_at, to_char(closes_at, 'HH24:MI') as closes_at
         from branch_hours where branch_id = any($1::uuid[]) order by weekday`,
      [rows.map((row) => row.id)],
    );
    return rows.map((row) => ({
      id: row.id,
      version: row.version,
      code: row.code,
      name: row.name,
      addressLine1: row.address_line1,
      addressLine2: row.address_line2,
      city: row.city,
      state: row.state,
      postalCode: row.postal_code,
      countryCode: row.country_code.trim(),
      timezone: row.timezone,
      phoneE164: row.phone_e164,
      email: row.email,
      isActive: row.is_active,
      hours: hours
        .filter((entry) => entry.branch_id === row.id)
        .map((entry) => ({ weekday: entry.weekday, opensAt: entry.opens_at, closesAt: entry.closes_at })),
    }));
  }

  private async holiday(executor: SqlExecutor, id: string): Promise<HolidayDto | null> {
    const { rows } = await executor.query<HolidayRow>(
      `select ${HOLIDAY_COLUMNS} from clinic_holidays h left join clinic_branches b on b.id = h.branch_id
        where h.id = $1`,
      [id],
    );
    return rows[0] ? toHoliday(rows[0]) : null;
  }
}
