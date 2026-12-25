import { Inject, Injectable } from '@nestjs/common';
import { type AuthenticatedUser } from '../../core/auth/authenticated-user';
import { PatientAccessService } from '../../core/auth/patient-access.service';
import { type AuditOrigin } from '../../core/audit/audit.service';
import { DATABASE, type Database } from '../../core/database/database';
import { likeTerm, parameters } from '../../core/database/sql-parameters';
import { AppError } from '../../core/errors/problem-details';
import { decodeKeyCursor, DEFAULT_PAGE_SIZE, keyPageOf } from '../../core/http/pagination';
import { type Language } from '../consents/consents.dto';
import { type ClinicalAccessState } from '../dashboards/therapist-dashboard.dto';
import { type AssignmentRole, type GuardianRelationship, type PatientStatus } from '../families/families.dto';
import { CURRENT_LINK, DISPLAY_NAME } from '../families/family-queries';
import {
  type TherapistPatientOverviewDto,
  type TherapistPatientPageDto,
  type TherapistPatientQueryDto,
} from './allocation.dto';

/** The caller's current, effective assignments: the relationship has_active_assignment checks. */
const MY_ASSIGNMENTS = `
  ta.status = 'active'
  and ta.starts_on <= clinic_today() and (ta.ends_on is null or ta.ends_on >= clinic_today())
  and tp.clinical_access_approved_at is not null and tp.clinical_access_revoked_at is null`;

interface PatientRow {
  id: string;
  display_name: string;
  date_of_birth: string;
  patient_number: string | null;
  status: PatientStatus;
  services: Array<{ code: string; name: string }>;
  roles: AssignmentRole[];
  assigned_since: string;
  sort_key: string;
}

interface OverviewRow {
  id: string;
  display_name: string;
  first_name: string;
  last_name: string | null;
  preferred_name: string | null;
  date_of_birth: string;
  preferred_language: Language;
  patient_number: string | null;
  status: PatientStatus;
  branch_name: string;
}

interface TeamRow {
  therapist_name: string;
  designation: string;
  role: AssignmentRole;
  service_code: string | null;
  service_name: string | null;
  starts_on: string;
  is_me: boolean;
}

interface GuardianRow {
  name: string;
  relationship: GuardianRelationship;
  is_primary: boolean;
  can_message: boolean;
  email: string;
  phone_e164: string | null;
}

const byName = (a: { name: string }, b: { name: string }) => a.name.localeCompare(b.name);

/**
 * My Patients (THR-02, THR-03): only patients with a current assignment, and only while the
 * therapist's clinical access is approved. Anything else is answered 404 and audited; supervisors
 * get nothing more here (supervision comes with the clinical records, M06).
 */
@Injectable()
export class TherapistPatientsService {
  constructor(
    @Inject(DATABASE) private readonly db: Database,
    private readonly patientAccess: PatientAccessService,
  ) {}

  async list(user: AuthenticatedUser, query: TherapistPatientQueryDto): Promise<TherapistPatientPageDto> {
    const access = await this.db.query<{ state: ClinicalAccessState }>(
      `select case when tp.clinical_access_revoked_at is not null then 'revoked'
                   when tp.clinical_access_approved_at is not null then 'approved'
                   else 'pending' end as state
         from therapist_profiles tp join employee_profiles ep on ep.id = tp.employee_profile_id
        where ep.user_id = $1`,
      [user.id],
    );
    const clinicalAccess = access.rows[0]?.state ?? 'pending';
    if (clinicalAccess !== 'approved') {
      return { clinicalAccess, items: [], nextCursor: null };
    }
    const limit = query.limit ?? DEFAULT_PAGE_SIZE;
    const cursor = decodeKeyCursor(query.cursor);
    const { values, p } = parameters();
    const where = [`ep.user_id = ${p(user.id)}`, MY_ASSIGNMENTS];
    if (query.q) {
      const term = p(likeTerm(query.q));
      where.push(`(concat_ws(' ', p.first_name, p.last_name) ilike '%' || ${term} || '%'
                   or p.preferred_name ilike '%' || ${term} || '%'
                   or p.patient_number ilike '%' || ${term} || '%')`);
    }
    if (query.serviceCode) {
      where.push(`exists (select 1 from therapist_assignments ta2 join services s2 on s2.id = ta2.service_id
                           where ta2.patient_id = p.id and ta2.therapist_profile_id = tp.id and ta2.status = 'active'
                             and s2.code = ${p(query.serviceCode)})`);
    }
    if (cursor) {
      where.push(
        `(lower(concat_ws(' ', p.first_name, p.last_name)), p.id) > (${p(cursor.key)}, ${p(cursor.id)}::uuid)`,
      );
    }
    const { rows } = await this.db.query<PatientRow>(
      `select p.id, ${DISPLAY_NAME} as display_name, p.date_of_birth, p.patient_number, p.status,
              coalesce(jsonb_agg(distinct jsonb_build_object('code', s.code, 'name', s.name))
                         filter (where s.id is not null), '[]') as services,
              array_agg(distinct ta.assignment_role) as roles,
              min(ta.starts_on) as assigned_since,
              lower(concat_ws(' ', p.first_name, p.last_name)) as sort_key
         from therapist_assignments ta
         join therapist_profiles tp on tp.id = ta.therapist_profile_id
         join employee_profiles ep on ep.id = tp.employee_profile_id
         join patient_profiles p on p.id = ta.patient_id
         left join services s on s.id = ta.service_id
        where ${where.join(' and ')}
        group by p.id
        order by lower(concat_ws(' ', p.first_name, p.last_name)), p.id
        limit ${p(limit + 1)}`,
      values,
    );
    const page = keyPageOf(rows, limit);
    return {
      clinicalAccess,
      items: page.rows.map((row) => ({
        patientId: row.id,
        displayName: row.display_name,
        dateOfBirth: row.date_of_birth,
        patientNumber: row.patient_number,
        status: row.status,
        services: [...row.services].sort(byName),
        roles: [...row.roles].sort(),
        assignedSince: row.assigned_since,
      })),
      nextCursor: page.nextCursor,
    };
  }

  async overview(
    user: AuthenticatedUser,
    origin: AuditOrigin,
    patientId: string,
  ): Promise<TherapistPatientOverviewDto> {
    await this.patientAccess.requireAssignedTherapist(user, origin, patientId, 'patient.read');
    const { rows } = await this.db.query<OverviewRow>(
      `select p.id, ${DISPLAY_NAME} as display_name, p.first_name, p.last_name, p.preferred_name, p.date_of_birth,
              p.preferred_language, p.patient_number, p.status, b.name as branch_name
         from patient_profiles p join clinic_branches b on b.id = p.branch_id
        where p.id = $1`,
      [patientId],
    );
    const patient = rows[0];
    if (!patient) {
      throw new AppError(404, 'not_found', 'The requested resource was not found.');
    }
    const team = await this.db.query<TeamRow>(
      `select ep.full_name as therapist_name, ep.designation, ta.assignment_role as role,
              s.code as service_code, s.name as service_name, ta.starts_on, ep.user_id is not distinct from $2 as is_me
         from therapist_assignments ta
         join therapist_profiles tp on tp.id = ta.therapist_profile_id
         join employee_profiles ep on ep.id = tp.employee_profile_id
         left join services s on s.id = ta.service_id
        where ta.patient_id = $1 and ta.status = 'active'
          and ta.starts_on <= clinic_today() and (ta.ends_on is null or ta.ends_on >= clinic_today())
          and ep.employment_status <> 'inactive'
        order by case ta.assignment_role when 'primary' then 0 when 'secondary' then 1 else 2 end,
                 ep.full_name, ta.id`,
      [patientId, user.id],
    );
    // Contact details only where the guardian's link allows messaging (THR-03, M04 decision 20).
    const guardians = await this.db.query<GuardianRow>(
      `select u.full_name as name, gr.relationship, gr.is_primary, gr.can_message, u.email, u.phone_e164
         from guardian_relationships gr
         join parent_profiles pp on pp.id = gr.parent_profile_id
         join users u on u.id = pp.user_id
        where gr.patient_id = $1 and u.status = 'active' and ${CURRENT_LINK}
        order by gr.is_primary desc, u.full_name, gr.id`,
      [patientId],
    );
    const careTeam = team.rows.map((row) => ({
      therapistName: row.therapist_name,
      designation: row.designation,
      role: row.role,
      service:
        row.service_code && row.service_name ? { code: row.service_code, name: row.service_name } : null,
      startsOn: row.starts_on,
      isMe: row.is_me,
    }));
    const mine = new Map<string, string>();
    for (const entry of careTeam) {
      if (entry.isMe && entry.service) {
        mine.set(entry.service.code, entry.service.name);
      }
    }
    return {
      patientId: patient.id,
      displayName: patient.display_name,
      firstName: patient.first_name,
      lastName: patient.last_name,
      preferredName: patient.preferred_name,
      dateOfBirth: patient.date_of_birth,
      preferredLanguage: patient.preferred_language,
      patientNumber: patient.patient_number,
      status: patient.status,
      branchName: patient.branch_name,
      myServices: [...mine].map(([code, name]) => ({ code, name })),
      careTeam,
      guardians: guardians.rows.map((row) => ({
        name: row.name,
        relationship: row.relationship,
        isPrimary: row.is_primary,
        canMessage: row.can_message,
        email: row.can_message ? row.email : null,
        phoneE164: row.can_message ? row.phone_e164 : null,
      })),
    };
  }
}
