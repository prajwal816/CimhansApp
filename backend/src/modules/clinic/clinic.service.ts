import { Inject, Injectable } from '@nestjs/common';
import { sql } from 'kysely';
import { DATABASE, type Database } from '../../core/database/database';
import { all, qb } from '../../core/database/query';
import { clinicSettings, invalidSetting } from '../../core/database/settings';
import { LANGUAGES, type Language } from '../consents/consents.dto';
import {
  type ClinicBranchDto,
  type ClinicDto,
  CONSULTATION_MODES,
  type ConsultationMode,
  type ServiceDivision,
  type UrgentHelpNumberDto,
} from './clinic.dto';

const SETTING_KEYS = [
  'clinic.name',
  'clinic.website',
  'clinic.consultation_modes',
  'clinic.languages',
  'clinic.details_confirmed',
  'support.urgent_help',
  'support.details_confirmed',
  'messaging.notice',
] as const;

type Settings = ReadonlyMap<string, unknown>;

const isText = (value: unknown): value is string => typeof value === 'string' && value.trim().length > 0;

function optionalText(settings: Settings, key: string): string | null {
  const value = settings.get(key);
  if (value === undefined || value === null) {
    return null;
  }
  if (!isText(value)) {
    throw invalidSetting(key);
  }
  return value;
}

function requiredText(settings: Settings, key: string): string {
  const value = optionalText(settings, key);
  if (value === null) {
    throw invalidSetting(key);
  }
  return value;
}

/** A confirmation flag. Missing means not confirmed: the app then marks the information. */
function confirmed(settings: Settings, key: string): boolean {
  const value = settings.get(key);
  if (value === undefined) {
    return false;
  }
  if (typeof value !== 'boolean') {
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

/** Dialled as shown: digits, optionally a leading + and spaces or hyphens between groups. */
const DIALLED_NUMBER = /^\+?[0-9][0-9 -]{1,19}$/;

function urgentHelp(settings: Settings): UrgentHelpNumberDto[] {
  const key = 'support.urgent_help';
  const value = settings.get(key);
  if (!Array.isArray(value)) {
    throw invalidSetting(key);
  }
  return value.map((entry: unknown) => {
    const { label, phone } = (entry ?? {}) as { label?: unknown; phone?: unknown };
    if (!isText(label) || typeof phone !== 'string' || !DIALLED_NUMBER.test(phone)) {
      throw invalidSetting(key);
    }
    return { label, phone };
  });
}

/**
 * Public clinic information (PAR-14): contact details and hours of the active branches, the
 * active services and the support content, all from the database (reference seeds, later the
 * clinic's own settings). Values CIMHANS has not confirmed are flagged, never filled in.
 */
@Injectable()
export class ClinicService {
  constructor(@Inject(DATABASE) private readonly db: Database) {}

  async information(): Promise<ClinicDto> {
    const settings = await clinicSettings(this.db, SETTING_KEYS);
    const branches = await all(
      this.db,
      qb
        .selectFrom('clinic_branches')
        .select([
          'id',
          'code',
          'name',
          'address_line1',
          'address_line2',
          'city',
          'state',
          'postal_code',
          'country_code',
          'phone_e164',
          'email',
          'timezone',
        ])
        .where('is_active', '=', true)
        .orderBy('created_at')
        .orderBy('code'),
    );
    const hours =
      branches.length === 0
        ? []
        : await all(
            this.db,
            qb
              .selectFrom('branch_hours')
              .select([
                'branch_id',
                'weekday',
                sql<string>`to_char(opens_at, 'HH24:MI')`.as('opens_at'),
                sql<string>`to_char(closes_at, 'HH24:MI')`.as('closes_at'),
              ])
              .where(
                'branch_id',
                'in',
                branches.map((branch) => branch.id),
              )
              .orderBy('weekday'),
          );
    const services = await all(
      this.db,
      qb
        .selectFrom('services')
        .select(['code', 'division', 'name', 'description'])
        .where('is_active', '=', true)
        .orderBy('sort_order')
        .orderBy('name'),
    );

    return {
      name: optionalText(settings, 'clinic.name'),
      website: optionalText(settings, 'clinic.website'),
      consultationModes: choices<ConsultationMode>(settings, 'clinic.consultation_modes', CONSULTATION_MODES),
      languages: choices<Language>(settings, 'clinic.languages', LANGUAGES),
      detailsConfirmed: confirmed(settings, 'clinic.details_confirmed'),
      branches: branches.map((branch): ClinicBranchDto => ({
        code: branch.code,
        name: branch.name,
        addressLines: [branch.address_line1, branch.address_line2].filter(isText),
        city: branch.city,
        state: branch.state,
        postalCode: branch.postal_code,
        countryCode: branch.country_code,
        phoneE164: branch.phone_e164,
        email: branch.email,
        timezone: branch.timezone,
        hours: hours
          .filter((row) => row.branch_id === branch.id)
          .map((row) => ({ weekday: row.weekday, opensAt: row.opens_at, closesAt: row.closes_at })),
      })),
      services: services.map((service) => ({
        code: service.code,
        division: service.division as ServiceDivision,
        name: service.name,
        description: service.description,
      })),
      support: {
        urgentHelp: urgentHelp(settings),
        messagingNotice: requiredText(settings, 'messaging.notice'),
        confirmed: confirmed(settings, 'support.details_confirmed'),
      },
    };
  }
}
