import { Inject, Injectable } from '@nestjs/common';
import { type AuthenticatedUser } from '../../core/auth/authenticated-user';
import { PatientAccessService } from '../../core/auth/patient-access.service';
import { type AuditOrigin, AuditService } from '../../core/audit/audit.service';
import { DATABASE, type Database, type SqlExecutor } from '../../core/database/database';
import { UnitOfWork } from '../../core/database/unit-of-work';
import { AppError } from '../../core/errors/problem-details';
import { type Language } from '../consents/consents.dto';
import { resolveBranch } from '../clinic/branches';
import {
  type ChildCareTeamDto,
  type ChildLinkStatus,
  type ChildListDto,
  type ChildListItemDto,
  type ChildProfileDto,
  type GuardianRelationship,
  type PatientStatus,
  type RegisterChildDto,
} from './families.dto';
import {
  careTeam,
  CURRENT_LINK,
  DISPLAY_NAME,
  type PermissionColumns,
  permissionsOf,
} from './family-queries';

export const FamilyErrors = {
  notFound: () => new AppError(404, 'not_found', 'The requested resource was not found.'),
  duplicateChild: () =>
    new AppError(
      409,
      'already_exists',
      'You have already registered a child with this first name and date of birth.',
    ),
  dateOfBirth: (message: string) =>
    new AppError(422, 'validation_failed', 'Some of the information is not valid.', undefined, [
      { field: 'dateOfBirth', message },
    ]),
  noParentProfile: () => new AppError(409, 'conflict', 'This account has no parent profile.'),
};

/**
 * The caller's links: verified and valid today, and the pending or rejected registrations the
 * parent made. A link the clinic added is shown once it is verified; revoked and expired links
 * are not shown (decision 10).
 */
const children = (onlyPatient = '') => `
  select p.id as patient_id, ${DISPLAY_NAME} as display_name, gr.relationship, gr.created_at,
         case when ${CURRENT_LINK} then 'verified' else gr.verification_status end as link_status,
         p.status as patient_status, p.patient_number
    from guardian_relationships gr
    join parent_profiles pp on pp.id = gr.parent_profile_id
    join patient_profiles p on p.id = gr.patient_id
   where pp.user_id = $1
     and ((${CURRENT_LINK})
          or (gr.verification_status in ('pending', 'rejected') and p.registered_by_user_id = $1))
     ${onlyPatient}
   order by gr.created_at, gr.id`;

interface ChildRow {
  patient_id: string;
  display_name: string;
  relationship: GuardianRelationship;
  created_at: Date;
  link_status: ChildLinkStatus;
  patient_status: PatientStatus;
  patient_number: string | null;
}

interface ProfileRow extends PermissionColumns {
  patient_id: string;
  display_name: string;
  first_name: string;
  last_name: string | null;
  preferred_name: string | null;
  date_of_birth: string;
  preferred_language: Language;
  patient_number: string | null;
  status: PatientStatus;
  branch_name: string;
  relationship: GuardianRelationship;
  is_primary: boolean;
}

const toListItem = (row: ChildRow): ChildListItemDto => {
  const verified = row.link_status === 'verified';
  return {
    patientId: row.patient_id,
    displayName: row.display_name,
    linkStatus: row.link_status,
    relationship: row.relationship,
    requestedAt: row.created_at,
    patientStatus: verified ? row.patient_status : null,
    patientNumber: verified ? row.patient_number : null,
  };
};

/**
 * Children as their parents see them (PAR-03, PAR-04, PAR-07). Registration creates a
 * prospective patient and a pending link and never consults other families' records, so it
 * reveals nothing about them; details need a verified, current link (404 otherwise, audited).
 */
@Injectable()
export class ChildrenService {
  constructor(
    @Inject(DATABASE) private readonly db: Database,
    private readonly unitOfWork: UnitOfWork,
    private readonly audit: AuditService,
    private readonly patientAccess: PatientAccessService,
  ) {}

  async list(user: AuthenticatedUser): Promise<ChildListDto> {
    const { rows } = await this.db.query<ChildRow>(children(), [user.id]);
    return { items: rows.map(toListItem) };
  }

  async register(
    user: AuthenticatedUser,
    origin: AuditOrigin,
    body: RegisterChildDto,
  ): Promise<ChildListItemDto> {
    return this.unitOfWork.run(user.id, async (tx) => {
      // Locking the parent's profile makes concurrent registrations by the same parent wait for
      // each other, so the duplicate check below cannot be passed twice.
      const profile = await tx.query<{ id: string }>(
        'select id from parent_profiles where user_id = $1 for update',
        [user.id],
      );
      const parentProfileId = profile.rows[0]?.id;
      if (!parentProfileId) {
        throw FamilyErrors.noParentProfile();
      }
      await checkDateOfBirth(tx, body.dateOfBirth);
      const duplicate = await tx.query<{ found: boolean }>(
        `select exists (
           select 1 from guardian_relationships gr join patient_profiles p on p.id = gr.patient_id
            where gr.parent_profile_id = $1
              and gr.verification_status in ('pending', 'verified')
              and lower(btrim(p.first_name)) = lower($2)
              and p.date_of_birth = $3::date) as found`,
        [parentProfileId, body.firstName, body.dateOfBirth],
      );
      if (duplicate.rows[0]?.found === true) {
        throw FamilyErrors.duplicateChild();
      }
      const branchId = await resolveBranch(tx, body.branchCode);
      const patient = await tx.query<{ id: string }>(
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
          user.id,
        ],
      );
      const patientId = patient.rows[0]!.id;
      const link = await tx.query<{ id: string }>(
        `insert into guardian_relationships (patient_id, parent_profile_id, relationship, relationship_note)
         values ($1, $2, $3, $4) returning id`,
        [patientId, parentProfileId, body.relationship, body.relationshipNote ?? null],
      );
      const linkId = link.rows[0]!.id;
      await this.audit.record(tx, origin, {
        action: 'child.register',
        outcome: 'success',
        entityType: 'guardian_link',
        entityId: linkId,
        patientId,
        details: { relationship: body.relationship },
      });
      const { rows } = await tx.query<ChildRow>(children('and p.id = $2'), [user.id, patientId]);
      return toListItem(rows[0]!);
    });
  }

  async profile(user: AuthenticatedUser, origin: AuditOrigin, patientId: string): Promise<ChildProfileDto> {
    await this.patientAccess.requireGuardian(user, origin, patientId, 'child.read');
    const { rows } = await this.db.query<ProfileRow>(
      `select p.id as patient_id, ${DISPLAY_NAME} as display_name, p.first_name, p.last_name, p.preferred_name,
              p.date_of_birth, p.preferred_language, p.patient_number, p.status, b.name as branch_name,
              gr.relationship, gr.is_primary,
              gr.can_book, gr.can_view_clinical_reports, gr.can_message, gr.can_manage_billing
         from patient_profiles p
         join clinic_branches b on b.id = p.branch_id
         join guardian_relationships gr on gr.patient_id = p.id
         join parent_profiles pp on pp.id = gr.parent_profile_id
        where p.id = $1 and pp.user_id = $2`,
      [patientId, user.id],
    );
    const row = rows[0];
    if (!row) {
      throw FamilyErrors.notFound();
    }
    const team = await careTeam(this.db, patientId);
    const services = new Map<string, string>();
    for (const member of team) {
      if (member.service) {
        services.set(member.service.code, member.service.name);
      }
    }
    const others = await this.db.query<{ name: string; relationship: GuardianRelationship }>(
      `select u.full_name as name, gr.relationship
         from guardian_relationships gr
         join parent_profiles pp on pp.id = gr.parent_profile_id
         join users u on u.id = pp.user_id
        where gr.patient_id = $1 and pp.user_id <> $2 and u.status = 'active' and ${CURRENT_LINK}
        order by gr.is_primary desc, u.full_name, gr.id`,
      [patientId, user.id],
    );
    return {
      patientId: row.patient_id,
      displayName: row.display_name,
      firstName: row.first_name,
      lastName: row.last_name,
      preferredName: row.preferred_name,
      dateOfBirth: row.date_of_birth,
      preferredLanguage: row.preferred_language,
      patientNumber: row.patient_number,
      status: row.status,
      branchName: row.branch_name,
      relationship: row.relationship,
      isPrimary: row.is_primary,
      permissions: permissionsOf(row),
      services: [...services].map(([code, name]) => ({ code, name })),
      careTeam: team,
      otherGuardians: others.rows.map((other) => ({ name: other.name, relationship: other.relationship })),
    };
  }

  async careTeam(user: AuthenticatedUser, origin: AuditOrigin, patientId: string): Promise<ChildCareTeamDto> {
    await this.patientAccess.requireGuardian(user, origin, patientId, 'care_team.view');
    return { items: await careTeam(this.db, patientId) };
  }
}

/** A date of birth after 1900-01-01 and not after today, clinic time (also checked for staff). */
export async function checkDateOfBirth(tx: SqlExecutor, dateOfBirth: string): Promise<void> {
  const { rows } = await tx.query<{ future: boolean; too_early: boolean }>(
    `select $1::date > clinic_today() as future, $1::date <= date '1900-01-01' as too_early`,
    [dateOfBirth],
  );
  if (rows[0]?.future === true) {
    throw FamilyErrors.dateOfBirth('dateOfBirth must not be after today');
  }
  if (rows[0]?.too_early === true) {
    throw FamilyErrors.dateOfBirth('dateOfBirth must be after 1900-01-01');
  }
}
