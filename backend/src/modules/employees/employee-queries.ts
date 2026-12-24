import { type SqlExecutor } from '../../core/database/database';
import { type ClinicalAccessState } from '../dashboards/therapist-dashboard.dto';
import { type InvitationStatus, type StaffAccountType } from '../accounts/invitations.dto';
import { type ConsultationMode } from '../clinic/clinic.dto';
import { type Language } from '../consents/consents.dto';
import { type UserStatus } from '../permissions/roles.dto';
import {
  type CredentialDto,
  type CredentialStatus,
  type CredentialType,
  type DirectoryCategory,
  type EmployeeDto,
  type EmployeeInvitationDto,
  type EmployeeSummaryDto,
  type EmploymentStatus,
  type ProfileChangeDto,
  type ProfileChangeStatus,
  type ProfileValuesDto,
  type ServiceRefDto,
} from './employees.dto';

// SQL shared by the employee endpoints. Values always travel as parameters ($n).

/** Clinical access of a therapist profile, as the dashboards report it (null: no profile). */
export const CLINICAL_ACCESS_SQL = `case
  when tp.id is null then null
  when tp.clinical_access_revoked_at is not null then 'revoked'
  when tp.clinical_access_approved_at is not null then 'approved'
  else 'pending' end`;

/** Invitation status, as GET /admin/invitations reports it. */
export const INVITATION_STATUS_SQL = (alias: string) => `case
  when ${alias}.accepted_at is not null then 'accepted'
  when ${alias}.revoked_at is not null then 'revoked'
  when ${alias}.expires_at <= now() then 'expired'
  else 'open' end`;

/** A verified credential whose valid-until date has passed counts as expired. */
export const CREDENTIAL_STATUS_SQL = `case
  when ec.verification_status = 'verified' and ec.valid_until < clinic_today() then 'expired'
  else ec.verification_status end`;

/** Columns of EmployeeSummaryDto for employee_profiles ep (with users u, therapist_profiles tp). */
export const EMPLOYEE_SUMMARY_COLUMNS = `
  ep.id, ep.employee_code, ep.full_name, ep.designation, ep.directory_category, ep.is_clinical,
  ep.employment_status, ep.directory_visible, lower(ep.full_name) as sort_key,
  u.id as user_id, u.account_type, u.status as user_status,
  coalesce((select array_agg(distinct r.key order by r.key)
              from user_roles ur join roles r on r.id = ur.role_id where ur.user_id = u.id), '{}') as roles,
  (select json_build_object('id', i.id, 'status', ${INVITATION_STATUS_SQL('i')}, 'roleKey', r.key,
                            'expiresAt', i.expires_at, 'createdAt', i.created_at)
     from invitations i join roles r on r.id = i.role_id
    where i.employee_profile_id = ep.id order by i.created_at desc, i.id desc limit 1) as invitation,
  (select json_build_object(
            'verified', count(*) filter (where s.status = 'verified'),
            'unverified', count(*) filter (where s.status = 'unverified'),
            'rejected', count(*) filter (where s.status = 'rejected'),
            'expired', count(*) filter (where s.status = 'expired'))
     from (select ${CREDENTIAL_STATUS_SQL} as status from employee_credentials ec
            where ec.employee_profile_id = ep.id) s) as credential_counts,
  ${CLINICAL_ACCESS_SQL} as clinical_access,
  coalesce((select json_agg(json_build_object('code', s.code, 'name', s.name) order by s.sort_order, s.name)
              from employee_services es join services s on s.id = es.service_id
             where es.employee_profile_id = ep.id and es.is_active), '[]') as services,
  exists (select 1 from employee_profile_changes c
           where c.employee_profile_id = ep.id and c.status = 'pending') as pending_change`;

export const EMPLOYEE_FROM = `
  from employee_profiles ep
  left join users u on u.id = ep.user_id
  left join therapist_profiles tp on tp.employee_profile_id = ep.id`;

export interface EmployeeSummaryRow {
  id: string;
  employee_code: string | null;
  full_name: string;
  designation: string;
  directory_category: string;
  is_clinical: boolean;
  employment_status: string;
  directory_visible: boolean;
  sort_key: string;
  user_id: string | null;
  account_type: string | null;
  user_status: string | null;
  roles: string[];
  invitation: { id: string; status: string; roleKey: string; expiresAt: string; createdAt: string } | null;
  credential_counts: { verified: number; unverified: number; rejected: number; expired: number };
  clinical_access: string | null;
  services: ServiceRefDto[];
  pending_change: boolean;
}

const invitationOf = (value: EmployeeSummaryRow['invitation']): EmployeeInvitationDto | null =>
  value
    ? {
        id: value.id,
        status: value.status as InvitationStatus,
        roleKey: value.roleKey,
        expiresAt: new Date(value.expiresAt),
        createdAt: new Date(value.createdAt),
      }
    : null;

export function toEmployeeSummary(row: EmployeeSummaryRow): EmployeeSummaryDto {
  return {
    id: row.id,
    employeeCode: row.employee_code,
    fullName: row.full_name,
    designation: row.designation,
    category: row.directory_category as DirectoryCategory,
    isClinical: row.is_clinical,
    employmentStatus: row.employment_status as EmploymentStatus,
    account:
      row.user_id && row.account_type && row.user_status
        ? {
            userId: row.user_id,
            accountType: row.account_type as StaffAccountType,
            status: row.user_status as UserStatus,
            roles: row.roles,
          }
        : null,
    invitation: invitationOf(row.invitation),
    credentials: {
      verified: Number(row.credential_counts.verified),
      unverified: Number(row.credential_counts.unverified),
      rejected: Number(row.credential_counts.rejected),
      expired: Number(row.credential_counts.expired),
    },
    directoryPublished: row.directory_visible,
    clinicalAccess: row.clinical_access as ClinicalAccessState | null,
    services: row.services,
    pendingProfileChange: row.pending_change,
  };
}

interface EmployeeDetailRow extends EmployeeSummaryRow {
  version: number;
  branch_code: string;
  work_email: string | null;
  work_phone_e164: string | null;
  joined_on: string | null;
  left_on: string | null;
  bio: string | null;
  experience_years: number | null;
  consultation_languages: string[];
  directory_approved_at: Date | null;
  therapist_profile_id: string | null;
  specializations: string[] | null;
  consultation_modes: string[] | null;
  clinical_access_approved_at: Date | null;
  requires_supervision: boolean | null;
  is_supervisor: boolean | null;
}

/** The approved values families see. */
export const profileValuesOf = (row: {
  bio: string | null;
  experience_years: number | null;
  consultation_languages: string[];
  specializations: string[] | null;
}): ProfileValuesDto => ({
  bio: row.bio,
  experienceYears: row.experience_years,
  languages: row.consultation_languages as Language[],
  specializations: row.specializations ?? [],
});

interface ProfileChangeRow {
  id: string;
  employee_profile_id: string;
  employee_name: string;
  status: string;
  bio: string | null;
  experience_years: number | null;
  consultation_languages: string[];
  specializations: string[];
  submitted_at: Date;
  reviewed_at: Date | null;
  review_note: string | null;
  current_bio: string | null;
  current_experience_years: number | null;
  current_languages: string[];
  current_specializations: string[] | null;
  cursor_at: string;
}

/** Columns of ProfileChangeDto for employee_profile_changes c with employee_profiles ep. */
export const PROFILE_CHANGE_SELECT = `
  select c.id, c.employee_profile_id, ep.full_name as employee_name, c.status, c.bio, c.experience_years,
         c.consultation_languages, c.specializations, c.submitted_at, c.reviewed_at, c.review_note,
         ep.bio as current_bio, ep.experience_years as current_experience_years,
         ep.consultation_languages as current_languages, tp.specializations as current_specializations,
         to_char(c.submitted_at at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"') as cursor_at
    from employee_profile_changes c
    join employee_profiles ep on ep.id = c.employee_profile_id
    left join therapist_profiles tp on tp.employee_profile_id = ep.id`;

export function toProfileChange(row: ProfileChangeRow): ProfileChangeDto {
  return {
    id: row.id,
    employeeProfileId: row.employee_profile_id,
    employeeName: row.employee_name,
    status: row.status as ProfileChangeStatus,
    proposed: profileValuesOf(row),
    current: profileValuesOf({
      bio: row.current_bio,
      experience_years: row.current_experience_years,
      consultation_languages: row.current_languages,
      specializations: row.current_specializations,
    }),
    submittedAt: row.submitted_at,
    reviewedAt: row.reviewed_at,
    reviewNote: row.review_note,
  };
}

export async function profileChangeRows(
  executor: SqlExecutor,
  where: string,
  params: readonly unknown[],
): Promise<ProfileChangeRow[]> {
  return (await executor.query<ProfileChangeRow>(`${PROFILE_CHANGE_SELECT} where ${where}`, params)).rows;
}

/** The administrative view of one employee, or undefined. */
export async function employeeDetail(executor: SqlExecutor, id: string): Promise<EmployeeDto | undefined> {
  const { rows } = await executor.query<EmployeeDetailRow>(
    `select ${EMPLOYEE_SUMMARY_COLUMNS},
            ep.version, b.code as branch_code, ep.work_email, ep.work_phone_e164, ep.joined_on, ep.left_on,
            ep.bio, ep.experience_years, ep.consultation_languages, ep.directory_approved_at,
            tp.id as therapist_profile_id, tp.specializations, tp.consultation_modes,
            tp.clinical_access_approved_at, tp.requires_supervision, tp.is_supervisor
       ${EMPLOYEE_FROM}
       join clinic_branches b on b.id = ep.branch_id
      where ep.id = $1`,
    [id],
  );
  const row = rows[0];
  if (!row) {
    return undefined;
  }
  const credentials = await executor.query<{
    id: string;
    credential_type: string;
    title: string;
    issuing_body: string | null;
    credential_number: string | null;
    valid_until: string | null;
    status: string;
    verified_at: Date | null;
    verified_by_name: string | null;
    show_in_directory: boolean;
  }>(
    `select ec.id, ec.credential_type, ec.title, ec.issuing_body, ec.credential_number, ec.valid_until,
            ${CREDENTIAL_STATUS_SQL} as status, ec.verified_at, v.full_name as verified_by_name, ec.show_in_directory
       from employee_credentials ec
       left join users v on v.id = ec.verified_by
      where ec.employee_profile_id = $1
      order by ec.created_at, ec.id`,
    [id],
  );
  const services = await executor.query<{ code: string; name: string; is_clinical: boolean }>(
    `select s.code, s.name, s.is_clinical
       from employee_services es join services s on s.id = es.service_id
      where es.employee_profile_id = $1 and es.is_active
      order by s.sort_order, s.name`,
    [id],
  );
  const invitations = await executor.query<{
    id: string;
    status: string;
    role_key: string;
    expires_at: Date;
    created_at: Date;
  }>(
    `select i.id, ${INVITATION_STATUS_SQL('i')} as status, r.key as role_key, i.expires_at, i.created_at
       from invitations i join roles r on r.id = i.role_id
      where i.employee_profile_id = $1
      order by i.created_at desc, i.id desc
      limit 5`,
    [id],
  );
  const change = (
    await profileChangeRows(executor, "c.employee_profile_id = $1 and c.status = 'pending'", [id])
  )[0];
  return {
    ...toEmployeeSummary(row),
    version: row.version,
    branchCode: row.branch_code,
    workEmail: row.work_email,
    workPhoneE164: row.work_phone_e164,
    joinedOn: row.joined_on,
    leftOn: row.left_on,
    bio: row.bio,
    experienceYears: row.experience_years,
    languages: row.consultation_languages as Language[],
    directoryApprovedAt: row.directory_approved_at,
    therapist: row.therapist_profile_id
      ? {
          therapistProfileId: row.therapist_profile_id,
          specializations: row.specializations ?? [],
          consultationModes: (row.consultation_modes ?? []) as ConsultationMode[],
          clinicalAccess: (row.clinical_access ?? 'pending') as ClinicalAccessState,
          clinicalAccessApprovedAt: row.clinical_access_approved_at,
          requiresSupervision: row.requires_supervision ?? false,
          isSupervisor: row.is_supervisor ?? false,
        }
      : null,
    credentialList: credentials.rows.map((credential): CredentialDto => ({
      id: credential.id,
      type: credential.credential_type as CredentialType,
      title: credential.title,
      issuingBody: credential.issuing_body,
      credentialNumber: credential.credential_number,
      validUntil: credential.valid_until,
      status: credential.status as CredentialStatus,
      verifiedAt: credential.verified_at,
      verifiedByName: credential.verified_by_name,
      showInDirectory: credential.show_in_directory,
    })),
    serviceList: services.rows.map((service) => ({
      code: service.code,
      name: service.name,
      isClinical: service.is_clinical,
    })),
    invitations: invitations.rows.map((invitation) => ({
      id: invitation.id,
      status: invitation.status as InvitationStatus,
      roleKey: invitation.role_key,
      expiresAt: invitation.expires_at,
      createdAt: invitation.created_at,
    })),
    profileChange: change ? toProfileChange(change) : null,
  };
}

/** Collects parameters for hand-written SQL: p(value) returns its placeholder. */
export function parameters(): { values: unknown[]; p: (value: unknown) => string } {
  const values: unknown[] = [];
  return {
    values,
    p: (value: unknown) => {
      values.push(value);
      return `$${values.length}`;
    },
  };
}

/** Escapes LIKE wildcards in a search term, for "ilike '%' || $n || '%'" (escape '\'). */
export const likeTerm = (term: string) => term.replace(/[\\%_]/g, (match) => `\\${match}`);
