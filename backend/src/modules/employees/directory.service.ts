import { Inject, Injectable } from '@nestjs/common';
import { DATABASE, type Database } from '../../core/database/database';
import { likeTerm, parameters } from '../../core/database/sql-parameters';
import { AppError } from '../../core/errors/problem-details';
import { decodeKeyCursor, DEFAULT_PAGE_SIZE, keyPageOf } from '../../core/http/pagination';
import { type ConsultationMode } from '../clinic/clinic.dto';
import { type Language } from '../consents/consents.dto';
import {
  type DirectoryCategory,
  type DirectoryCredentialDto,
  type DirectoryEmployeeDto,
  type DirectoryFiltersDto,
  type DirectoryPageDto,
  type DirectoryQueryDto,
  type ServiceRefDto,
} from './employees.dto';

/**
 * Who is listed (PAR-08, E4): profiles an admin published, of employees who are not inactive and
 * whose account, if they have one, is active. Suspended or deactivated accounts drop out at once.
 */
export const LISTED = `ep.directory_visible
  and ep.employment_status <> 'inactive'
  and (ep.user_id is null or exists (select 1 from users du where du.id = ep.user_id and du.status = 'active'))`;

/** Only these columns ever leave the directory: no contact details, codes or credential numbers. */
const DIRECTORY_COLUMNS = `
  ep.id, ep.full_name, lower(ep.full_name) as sort_key, ep.designation, ep.directory_category, ep.is_clinical,
  ep.bio, ep.experience_years, ep.consultation_languages,
  coalesce(tp.specializations, '{}') as specializations,
  coalesce(tp.consultation_modes, '{}') as consultation_modes,
  coalesce((select json_agg(json_build_object('code', s.code, 'name', s.name) order by s.sort_order, s.name)
              from employee_services es join services s on s.id = es.service_id
             where es.employee_profile_id = ep.id and es.is_active and s.is_active), '[]') as services,
  coalesce((select json_agg(json_build_object('title', ec.title, 'issuingBody', ec.issuing_body)
                            order by ec.created_at, ec.id)
              from employee_credentials ec
             where ec.employee_profile_id = ep.id and ec.verification_status = 'verified' and ec.show_in_directory
               and (ec.valid_until is null or ec.valid_until >= clinic_today())), '[]') as credentials`;

interface DirectoryRow {
  id: string;
  full_name: string;
  sort_key: string;
  designation: string;
  directory_category: string;
  is_clinical: boolean;
  bio: string | null;
  experience_years: number | null;
  consultation_languages: string[];
  specializations: string[];
  consultation_modes: string[];
  services: ServiceRefDto[];
  credentials: DirectoryCredentialDto[];
}

const toDirectoryEmployee = (row: DirectoryRow): DirectoryEmployeeDto => ({
  id: row.id,
  displayName: row.full_name,
  designation: row.designation,
  category: row.directory_category as DirectoryCategory,
  isClinical: row.is_clinical,
  bio: row.bio,
  experienceYears: row.experience_years,
  languages: row.consultation_languages as Language[],
  specializations: row.specializations,
  consultationModes: row.consultation_modes as ConsultationMode[],
  services: row.services,
  credentials: row.credentials,
});

/** The employee directory every account type may read (directory.view). */
@Injectable()
export class DirectoryService {
  constructor(@Inject(DATABASE) private readonly db: Database) {}

  async list(query: DirectoryQueryDto): Promise<DirectoryPageDto> {
    const limit = query.limit ?? DEFAULT_PAGE_SIZE;
    const cursor = decodeKeyCursor(query.cursor);
    const { values, p } = parameters();
    const where = [LISTED];
    if (query.q) {
      where.push(`ep.full_name ilike '%' || ${p(likeTerm(query.q))} || '%'`);
    }
    if (query.specialization) {
      where.push(
        `exists (select 1 from unnest(tp.specializations) sp where lower(sp) = lower(${p(query.specialization)}))`,
      );
    }
    if (query.serviceCode) {
      where.push(`exists (select 1 from employee_services es join services s on s.id = es.service_id
                          where es.employee_profile_id = ep.id and es.is_active and s.is_active
                            and s.code = ${p(query.serviceCode)})`);
    }
    if (query.language) {
      where.push(`${p(query.language)} = any(ep.consultation_languages)`);
    }
    if (cursor) {
      where.push(`(lower(ep.full_name), ep.id) > (${p(cursor.key)}, ${p(cursor.id)}::uuid)`);
    }
    const { rows } = await this.db.query<DirectoryRow>(
      `select ${DIRECTORY_COLUMNS}
         from employee_profiles ep
         left join therapist_profiles tp on tp.employee_profile_id = ep.id
        where ${where.join(' and ')}
        order by lower(ep.full_name), ep.id
        limit ${p(limit + 1)}`,
      values,
    );
    const page = keyPageOf(rows, limit);
    return { items: page.rows.map(toDirectoryEmployee), nextCursor: page.nextCursor };
  }

  async get(id: string): Promise<DirectoryEmployeeDto> {
    const { rows } = await this.db.query<DirectoryRow>(
      `select ${DIRECTORY_COLUMNS}
         from employee_profiles ep
         left join therapist_profiles tp on tp.employee_profile_id = ep.id
        where ep.id = $1 and ${LISTED}`,
      [id],
    );
    const row = rows[0];
    if (!row) {
      throw new AppError(404, 'not_found', 'The requested resource was not found.');
    }
    return toDirectoryEmployee(row);
  }

  /** The filter values that find somebody: specialisations, services and languages of listed profiles. */
  async filters(): Promise<DirectoryFiltersDto> {
    const { rows } = await this.db.query<{
      specializations: string[];
      services: ServiceRefDto[];
      languages: string[];
    }>(
      `with listed as (
         select ep.id, ep.consultation_languages, tp.specializations
           from employee_profiles ep left join therapist_profiles tp on tp.employee_profile_id = ep.id
          where ${LISTED})
       select coalesce((select array_agg(distinct sp order by sp) from listed, unnest(listed.specializations) sp), '{}')
                as specializations,
              coalesce((select json_agg(json_build_object('code', x.code, 'name', x.name) order by x.sort_order, x.name)
                          from (select distinct s.code, s.name, s.sort_order
                                  from listed join employee_services es on es.employee_profile_id = listed.id
                                  join services s on s.id = es.service_id
                                 where es.is_active and s.is_active) x), '[]') as services,
              coalesce((select array_agg(distinct lang order by lang)
                          from listed, unnest(listed.consultation_languages) lang), '{}') as languages`,
    );
    const row = rows[0]!;
    return {
      specializations: row.specializations,
      services: row.services,
      languages: row.languages as Language[],
    };
  }
}
