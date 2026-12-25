import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  IsBoolean,
  IsEmail,
  IsIn,
  IsOptional,
  IsString,
  IsUUID,
  Length,
  Matches,
  MaxLength,
} from 'class-validator';
import { LANGUAGES, type Language } from '../consents/consents.dto';
import { ServiceRefDto } from '../employees/employees.dto';
import { USER_STATUSES, type UserStatus } from '../permissions/roles.dto';
import { PageQueryDto } from '../../core/http/pagination';
import { IsCalendarDate, NotNullWhenGiven, Trim } from '../../core/http/dto-helpers';

/** PRD §7.6; the database enforces the transitions. */
export const PATIENT_STATUSES = ['prospective', 'active', 'on_hold', 'discharged', 'archived'] as const;
export type PatientStatus = (typeof PATIENT_STATUSES)[number];

export const GUARDIAN_RELATIONSHIPS = [
  'mother',
  'father',
  'legal_guardian',
  'grandparent',
  'sibling',
  'other_family',
  'caregiver',
  'other',
] as const;
export type GuardianRelationship = (typeof GUARDIAN_RELATIONSHIPS)[number];

/** PRD §7.5: pending → verified | rejected, verified → revoked; rejected and revoked are final. */
export const GUARDIAN_LINK_STATUSES = ['pending', 'verified', 'rejected', 'revoked'] as const;
export type GuardianLinkStatus = (typeof GUARDIAN_LINK_STATUSES)[number];

/**
 * A parent's own view of a link. verified means verified and valid today; pending and rejected
 * are shown only for children the parent registered; revoked and expired links are not listed.
 */
export const CHILD_LINK_STATUSES = ['pending', 'verified', 'rejected'] as const;
export type ChildLinkStatus = (typeof CHILD_LINK_STATUSES)[number];

export const VERIFICATION_METHODS = [
  'in_person_documents',
  'court_order_reviewed',
  'existing_clinic_record',
  'other',
] as const;
export type VerificationMethod = (typeof VERIFICATION_METHODS)[number];

export const ASSIGNMENT_ROLES = ['primary', 'secondary', 'assessor'] as const;
export type AssignmentRole = (typeof ASSIGNMENT_ROLES)[number];

const BRANCH_CODE = /^[a-z0-9-]{2,32}$/;

/** Each guardian capability on its own (05-permissions.md §3); none implies another. */
export class GuardianPermissionsDto {
  @ApiProperty()
  readonly canBook!: boolean;

  @ApiProperty()
  readonly canViewClinicalReports!: boolean;

  @ApiProperty()
  readonly canMessage!: boolean;

  @ApiProperty()
  readonly canManageBilling!: boolean;
}

// ─── Parent: children ────────────────────────────────────────────────────

/** Only what registration needs (PAR-03): no medical history, no identity documents. */
export class RegisterChildDto {
  @ApiProperty({ maxLength: 80, example: 'Sample' })
  @Trim()
  @IsString()
  @Length(1, 80)
  readonly firstName!: string;

  @ApiPropertyOptional({ maxLength: 80, example: 'Child Five' })
  @IsOptional()
  @Trim()
  @IsString()
  @Length(1, 80)
  readonly lastName?: string;

  @ApiPropertyOptional({ maxLength: 80 })
  @IsOptional()
  @Trim()
  @IsString()
  @Length(1, 80)
  readonly preferredName?: string;

  @ApiProperty({ type: String, format: 'date', description: 'After 1900-01-01, not after today' })
  @IsCalendarDate()
  readonly dateOfBirth!: string;

  @ApiProperty({ enum: LANGUAGES, enumName: 'Language' })
  @IsIn(LANGUAGES)
  readonly preferredLanguage!: Language;

  @ApiProperty({ enum: GUARDIAN_RELATIONSHIPS, enumName: 'GuardianRelationship' })
  @IsIn(GUARDIAN_RELATIONSHIPS)
  readonly relationship!: GuardianRelationship;

  @ApiPropertyOptional({ maxLength: 200 })
  @IsOptional()
  @Trim()
  @IsString()
  @Length(1, 200)
  readonly relationshipNote?: string;

  @ApiPropertyOptional({
    example: 'nizampet',
    description: 'Needed only when the clinic has several branches',
  })
  @IsOptional()
  @Matches(BRANCH_CODE)
  readonly branchCode?: string;
}

/** One of the caller's links. Patient status and number only once the link is verified. */
export class ChildListItemDto {
  @ApiProperty({ format: 'uuid' })
  readonly patientId!: string;

  @ApiProperty({ example: 'Sample Child One' })
  readonly displayName!: string;

  @ApiProperty({ enum: CHILD_LINK_STATUSES, enumName: 'ChildLinkStatus' })
  readonly linkStatus!: ChildLinkStatus;

  @ApiProperty({ enum: GUARDIAN_RELATIONSHIPS, enumName: 'GuardianRelationship' })
  readonly relationship!: GuardianRelationship;

  @ApiProperty({ type: String, format: 'date-time' })
  readonly requestedAt!: Date;

  @ApiProperty({ enum: PATIENT_STATUSES, enumName: 'PatientStatus', nullable: true })
  readonly patientStatus!: PatientStatus | null;

  @ApiProperty({ type: String, nullable: true, example: 'CIM-2026-000001' })
  readonly patientNumber!: string | null;
}

export class ChildListDto {
  @ApiProperty({ type: [ChildListItemDto] })
  readonly items!: ChildListItemDto[];
}

/** A current assignment as families see it: no contact details (COM-08). */
export class ChildCareTeamMemberDto {
  @ApiProperty({ example: 'Sample Speech Therapist' })
  readonly name!: string;

  @ApiProperty({ example: 'Speech and Language Pathologist' })
  readonly designation!: string;

  @ApiProperty({ enum: ASSIGNMENT_ROLES, enumName: 'AssignmentRole' })
  readonly role!: AssignmentRole;

  @ApiProperty({ type: ServiceRefDto, nullable: true })
  readonly service!: ServiceRefDto | null;

  @ApiProperty({
    type: String,
    format: 'uuid',
    nullable: true,
    description: 'The directory profile, when it is published (GET /directory/employees/{id})',
  })
  readonly directoryId!: string | null;
}

export class ChildCareTeamDto {
  @ApiProperty({ type: [ChildCareTeamMemberDto] })
  readonly items!: ChildCareTeamMemberDto[];
}

export class OtherGuardianDto {
  @ApiProperty({ example: 'Sample Parent Two' })
  readonly name!: string;

  @ApiProperty({ enum: GUARDIAN_RELATIONSHIPS, enumName: 'GuardianRelationship' })
  readonly relationship!: GuardianRelationship;
}

/** PAR-04: the authorised details of one child; appointments, activities and reports come later. */
export class ChildProfileDto {
  @ApiProperty({ format: 'uuid' })
  readonly patientId!: string;

  @ApiProperty({ example: 'Sample Child One' })
  readonly displayName!: string;

  @ApiProperty()
  readonly firstName!: string;

  @ApiProperty({ type: String, nullable: true })
  readonly lastName!: string | null;

  @ApiProperty({ type: String, nullable: true })
  readonly preferredName!: string | null;

  @ApiProperty({ type: String, format: 'date' })
  readonly dateOfBirth!: string;

  @ApiProperty({ enum: LANGUAGES, enumName: 'Language' })
  readonly preferredLanguage!: Language;

  @ApiProperty({ type: String, nullable: true, description: 'Assigned at activation' })
  readonly patientNumber!: string | null;

  @ApiProperty({ enum: PATIENT_STATUSES, enumName: 'PatientStatus' })
  readonly status!: PatientStatus;

  @ApiProperty({ example: 'CIMHANS Nizampet' })
  readonly branchName!: string;

  @ApiProperty({ enum: GUARDIAN_RELATIONSHIPS, enumName: 'GuardianRelationship' })
  readonly relationship!: GuardianRelationship;

  @ApiProperty({ description: 'The caller is the primary guardian' })
  readonly isPrimary!: boolean;

  @ApiProperty({ type: GuardianPermissionsDto, description: "The caller's permissions for this child" })
  readonly permissions!: GuardianPermissionsDto;

  @ApiProperty({ type: [ServiceRefDto], description: 'Services of the current assignments' })
  readonly services!: ServiceRefDto[];

  @ApiProperty({ type: [ChildCareTeamMemberDto] })
  readonly careTeam!: ChildCareTeamMemberDto[];

  @ApiProperty({
    type: [OtherGuardianDto],
    description: 'Other verified guardians: name and relationship only',
  })
  readonly otherGuardians!: OtherGuardianDto[];
}

// ─── Admin: patients ─────────────────────────────────────────────────────

export class PatientListQueryDto extends PageQueryDto {
  @ApiPropertyOptional({ maxLength: 120, description: 'Name or patient number' })
  @IsOptional()
  @Trim()
  @IsString()
  @MaxLength(120)
  readonly q?: string;

  @ApiPropertyOptional({ enum: PATIENT_STATUSES, enumName: 'PatientStatus' })
  @IsOptional()
  @IsIn(PATIENT_STATUSES)
  readonly status?: PatientStatus;

  @ApiPropertyOptional({ example: 'nizampet' })
  @IsOptional()
  @Matches(BRANCH_CODE)
  readonly branchCode?: string;
}

export class GuardianCountsDto {
  @ApiProperty({ type: 'integer' })
  readonly verified!: number;

  @ApiProperty({ type: 'integer' })
  readonly pending!: number;
}

/** Administrative patient record: demographics and statuses, never clinical content (ADM-02). */
export class AdminPatientSummaryDto {
  @ApiProperty({ format: 'uuid' })
  readonly id!: string;

  @ApiProperty({ type: String, nullable: true, example: 'CIM-2026-000001' })
  readonly patientNumber!: string | null;

  @ApiProperty({ example: 'Sample Child One' })
  readonly displayName!: string;

  @ApiProperty()
  readonly firstName!: string;

  @ApiProperty({ type: String, nullable: true })
  readonly lastName!: string | null;

  @ApiProperty({ type: String, nullable: true })
  readonly preferredName!: string | null;

  @ApiProperty({ type: String, format: 'date' })
  readonly dateOfBirth!: string;

  @ApiProperty({ description: 'Under 18 today (clinic time): activation needs a verified guardian' })
  readonly isMinor!: boolean;

  @ApiProperty({ enum: PATIENT_STATUSES, enumName: 'PatientStatus' })
  readonly status!: PatientStatus;

  @ApiProperty({ example: 'nizampet' })
  readonly branchCode!: string;

  @ApiProperty({ type: GuardianCountsDto })
  readonly guardians!: GuardianCountsDto;

  @ApiProperty({ type: 'integer' })
  readonly activeAssignments!: number;

  @ApiProperty({ type: String, format: 'date-time' })
  readonly createdAt!: Date;
}

export class AdminPatientPageDto {
  @ApiProperty({ type: [AdminPatientSummaryDto] })
  readonly items!: AdminPatientSummaryDto[];

  @ApiProperty({ type: String, nullable: true })
  readonly nextCursor!: string | null;
}

export class PersonRefDto {
  @ApiProperty({ format: 'uuid' })
  readonly userId!: string;

  @ApiProperty({ example: 'Sample Front Desk' })
  readonly name!: string;
}

export class LinkedParentDto {
  @ApiProperty({ format: 'uuid' })
  readonly userId!: string;

  @ApiProperty({ example: 'Sample Parent One' })
  readonly fullName!: string;

  @ApiProperty({ example: 'sample.parent.one@example.com' })
  readonly email!: string;

  @ApiProperty({ type: String, nullable: true })
  readonly phoneE164!: string | null;

  @ApiProperty({ enum: USER_STATUSES, enumName: 'UserStatus' })
  readonly accountStatus!: UserStatus;
}

export class PatientGuardianLinkDto {
  @ApiProperty({ format: 'uuid' })
  readonly id!: string;

  @ApiProperty({ enum: GUARDIAN_LINK_STATUSES, enumName: 'GuardianLinkStatus' })
  readonly status!: GuardianLinkStatus;

  @ApiProperty({ enum: GUARDIAN_RELATIONSHIPS, enumName: 'GuardianRelationship' })
  readonly relationship!: GuardianRelationship;

  @ApiProperty()
  readonly isPrimary!: boolean;

  @ApiProperty({ type: GuardianPermissionsDto })
  readonly permissions!: GuardianPermissionsDto;

  @ApiProperty({ type: LinkedParentDto })
  readonly parent!: LinkedParentDto;

  @ApiProperty({ type: String, format: 'date-time' })
  readonly createdAt!: Date;
}

export class PatientAssignmentDto {
  @ApiProperty({ format: 'uuid' })
  readonly id!: string;

  @ApiProperty({ example: 'Sample Speech Therapist' })
  readonly therapistName!: string;

  @ApiProperty({ type: ServiceRefDto, nullable: true })
  readonly service!: ServiceRefDto | null;

  @ApiProperty({ enum: ASSIGNMENT_ROLES, enumName: 'AssignmentRole' })
  readonly role!: AssignmentRole;

  @ApiProperty({ type: String, format: 'date' })
  readonly startsOn!: string;
}

export class AdminPatientDto extends AdminPatientSummaryDto {
  @ApiProperty({ type: 'integer', description: 'Send as If-Match to update' })
  readonly version!: number;

  @ApiProperty({ enum: LANGUAGES, enumName: 'Language' })
  readonly preferredLanguage!: Language;

  @ApiProperty({ example: 'CIMHANS Nizampet' })
  readonly branchName!: string;

  @ApiProperty({ type: PersonRefDto, description: 'Who registered the patient (a parent or staff)' })
  readonly registeredBy!: PersonRefDto;

  @ApiProperty({ type: String, format: 'date-time', nullable: true })
  readonly activatedAt!: Date | null;

  @ApiProperty({ type: PersonRefDto, nullable: true })
  readonly activatedBy!: PersonRefDto | null;

  @ApiProperty({ type: [PatientGuardianLinkDto] })
  readonly guardianLinks!: PatientGuardianLinkDto[];

  @ApiProperty({ type: [PatientAssignmentDto], description: 'Current assignments' })
  readonly assignments!: PatientAssignmentDto[];
}

export class CreatePatientDto {
  @ApiProperty({ maxLength: 80, example: 'Sample' })
  @Trim()
  @IsString()
  @Length(1, 80)
  readonly firstName!: string;

  @ApiPropertyOptional({ maxLength: 80 })
  @IsOptional()
  @Trim()
  @IsString()
  @Length(1, 80)
  readonly lastName?: string;

  @ApiPropertyOptional({ maxLength: 80 })
  @IsOptional()
  @Trim()
  @IsString()
  @Length(1, 80)
  readonly preferredName?: string;

  @ApiProperty({ type: String, format: 'date', description: 'After 1900-01-01, not after today' })
  @IsCalendarDate()
  readonly dateOfBirth!: string;

  @ApiProperty({ enum: LANGUAGES, enumName: 'Language' })
  @IsIn(LANGUAGES)
  readonly preferredLanguage!: Language;

  @ApiPropertyOptional({
    example: 'nizampet',
    description: 'Needed only when the clinic has several branches',
  })
  @IsOptional()
  @Matches(BRANCH_CODE)
  readonly branchCode?: string;
}

/** Leave a field out to keep it; null clears lastName or preferredName. */
export class UpdatePatientDto {
  @ApiPropertyOptional({ maxLength: 80 })
  @NotNullWhenGiven()
  @Trim()
  @IsString()
  @Length(1, 80)
  readonly firstName?: string;

  @ApiPropertyOptional({ type: String, maxLength: 80, nullable: true })
  @IsOptional()
  @Trim()
  @IsString()
  @Length(1, 80)
  readonly lastName?: string | null;

  @ApiPropertyOptional({ type: String, maxLength: 80, nullable: true })
  @IsOptional()
  @Trim()
  @IsString()
  @Length(1, 80)
  readonly preferredName?: string | null;

  @ApiPropertyOptional({ type: String, format: 'date' })
  @NotNullWhenGiven()
  @IsCalendarDate()
  readonly dateOfBirth?: string;

  @ApiPropertyOptional({ enum: LANGUAGES, enumName: 'Language' })
  @NotNullWhenGiven()
  @IsIn(LANGUAGES)
  readonly preferredLanguage?: Language;

  @ApiPropertyOptional({ example: 'nizampet' })
  @NotNullWhenGiven()
  @Matches(BRANCH_CODE)
  readonly branchCode?: string;
}

/** Staff link an existing parent account, found by its exact email (decision 9). */
export class AddGuardianLinkDto {
  @ApiProperty({ maxLength: 254, example: 'sample.parent.two@example.com' })
  @Trim()
  @IsEmail()
  @MaxLength(254)
  readonly parentEmail!: string;

  @ApiProperty({ enum: GUARDIAN_RELATIONSHIPS, enumName: 'GuardianRelationship' })
  @IsIn(GUARDIAN_RELATIONSHIPS)
  readonly relationship!: GuardianRelationship;

  @ApiPropertyOptional({ maxLength: 200 })
  @IsOptional()
  @Trim()
  @IsString()
  @Length(1, 200)
  readonly relationshipNote?: string;
}

// ─── Admin: guardian links ───────────────────────────────────────────────

export class GuardianLinkListQueryDto extends PageQueryDto {
  @ApiPropertyOptional({ enum: GUARDIAN_LINK_STATUSES, enumName: 'GuardianLinkStatus' })
  @IsOptional()
  @IsIn(GUARDIAN_LINK_STATUSES)
  readonly status?: GuardianLinkStatus;

  @ApiPropertyOptional({ maxLength: 120, description: "Child's name, parent's name or email" })
  @IsOptional()
  @Trim()
  @IsString()
  @MaxLength(120)
  readonly q?: string;

  @ApiPropertyOptional({ format: 'uuid' })
  @IsOptional()
  @IsUUID()
  readonly patientId?: string;
}

export class LinkedPatientDto {
  @ApiProperty({ format: 'uuid' })
  readonly id!: string;

  @ApiProperty({ example: 'Sample Child Two' })
  readonly displayName!: string;

  @ApiProperty({ type: String, format: 'date' })
  readonly dateOfBirth!: string;

  @ApiProperty()
  readonly isMinor!: boolean;

  @ApiProperty({ type: String, nullable: true })
  readonly patientNumber!: string | null;

  @ApiProperty({ enum: PATIENT_STATUSES, enumName: 'PatientStatus' })
  readonly status!: PatientStatus;
}

export class GuardianVerificationDto {
  @ApiProperty({ enum: VERIFICATION_METHODS, enumName: 'GuardianVerificationMethod' })
  readonly method!: VerificationMethod;

  @ApiProperty({ type: String, nullable: true, description: 'Null only for links verified before M04' })
  readonly note!: string | null;

  @ApiProperty({ type: String, format: 'date-time' })
  readonly verifiedAt!: Date;

  @ApiProperty({ type: String, nullable: true })
  readonly verifiedBy!: string | null;
}

export class GuardianRevocationDto {
  @ApiProperty({ type: String, format: 'date-time' })
  readonly revokedAt!: Date;

  @ApiProperty({ type: String, nullable: true })
  readonly revokedBy!: string | null;

  @ApiProperty({ type: String, nullable: true })
  readonly reason!: string | null;
}

export class GuardianLinkDto {
  @ApiProperty({ format: 'uuid' })
  readonly id!: string;

  @ApiProperty({ type: 'integer', description: 'Send as If-Match to update' })
  readonly version!: number;

  @ApiProperty({ enum: GUARDIAN_LINK_STATUSES, enumName: 'GuardianLinkStatus' })
  readonly status!: GuardianLinkStatus;

  @ApiProperty({ enum: GUARDIAN_RELATIONSHIPS, enumName: 'GuardianRelationship' })
  readonly relationship!: GuardianRelationship;

  @ApiProperty({ type: String, nullable: true })
  readonly relationshipNote!: string | null;

  @ApiProperty()
  readonly isPrimary!: boolean;

  @ApiProperty({ type: GuardianPermissionsDto })
  readonly permissions!: GuardianPermissionsDto;

  @ApiProperty({ type: String, format: 'date' })
  readonly validFrom!: string;

  @ApiProperty({ type: String, format: 'date', nullable: true })
  readonly validUntil!: string | null;

  @ApiProperty({ description: 'The parent registered the child themselves (otherwise staff added the link)' })
  readonly requestedByParent!: boolean;

  @ApiProperty({ type: String, format: 'date-time' })
  readonly createdAt!: Date;

  @ApiProperty({ type: LinkedPatientDto })
  readonly patient!: LinkedPatientDto;

  @ApiProperty({ type: LinkedParentDto })
  readonly parent!: LinkedParentDto;

  @ApiProperty({ type: GuardianVerificationDto, nullable: true })
  readonly verification!: GuardianVerificationDto | null;

  @ApiProperty({ type: String, nullable: true })
  readonly rejectedReason!: string | null;

  @ApiProperty({ type: GuardianRevocationDto, nullable: true })
  readonly revocation!: GuardianRevocationDto | null;
}

export class GuardianLinkPageDto {
  @ApiProperty({ type: [GuardianLinkDto] })
  readonly items!: GuardianLinkDto[];

  @ApiProperty({ type: String, nullable: true })
  readonly nextCursor!: string | null;
}

export class GuardianLinkEventDto {
  @ApiProperty({ example: 'guardian_link.verify' })
  readonly action!: string;

  @ApiProperty({ type: String, format: 'date-time' })
  readonly occurredAt!: Date;

  @ApiProperty({ type: String, nullable: true, example: 'Sample Front Desk' })
  readonly actorName!: string | null;
}

export class GuardianLinkDetailDto extends GuardianLinkDto {
  @ApiProperty({ type: [GuardianLinkEventDto], description: 'Verification history, oldest first' })
  readonly history!: GuardianLinkEventDto[];
}

/** Flags left out keep their current value (all true unless changed). */
export class VerifyGuardianLinkDto {
  @ApiProperty({ enum: VERIFICATION_METHODS, enumName: 'GuardianVerificationMethod' })
  @IsIn(VERIFICATION_METHODS)
  readonly method!: VerificationMethod;

  @ApiProperty({ minLength: 5, maxLength: 500, description: 'What was checked; required (D8)' })
  @Trim()
  @IsString()
  @Length(5, 500)
  readonly note!: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  readonly isPrimary?: boolean;

  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  readonly canBook?: boolean;

  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  readonly canViewClinicalReports?: boolean;

  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  readonly canMessage?: boolean;

  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  readonly canManageBilling?: boolean;

  @ApiPropertyOptional({ type: String, format: 'date', description: 'Last day the link is valid' })
  @IsOptional()
  @IsCalendarDate()
  readonly validUntil?: string;
}

export class GuardianLinkReasonDto {
  @ApiProperty({ minLength: 5, maxLength: 500 })
  @Trim()
  @IsString()
  @Length(5, 500)
  readonly reason!: string;
}

/** Leave a field out to keep it; null clears relationshipNote or validUntil. */
export class UpdateGuardianLinkDto {
  @ApiPropertyOptional({ enum: GUARDIAN_RELATIONSHIPS, enumName: 'GuardianRelationship' })
  @NotNullWhenGiven()
  @IsIn(GUARDIAN_RELATIONSHIPS)
  readonly relationship?: GuardianRelationship;

  @ApiPropertyOptional({ type: String, maxLength: 200, nullable: true })
  @IsOptional()
  @Trim()
  @IsString()
  @Length(1, 200)
  readonly relationshipNote?: string | null;

  @ApiPropertyOptional()
  @NotNullWhenGiven()
  @IsBoolean()
  readonly isPrimary?: boolean;

  @ApiPropertyOptional()
  @NotNullWhenGiven()
  @IsBoolean()
  readonly canBook?: boolean;

  @ApiPropertyOptional()
  @NotNullWhenGiven()
  @IsBoolean()
  readonly canViewClinicalReports?: boolean;

  @ApiPropertyOptional()
  @NotNullWhenGiven()
  @IsBoolean()
  readonly canMessage?: boolean;

  @ApiPropertyOptional()
  @NotNullWhenGiven()
  @IsBoolean()
  readonly canManageBilling?: boolean;

  @ApiPropertyOptional({ type: String, format: 'date', nullable: true })
  @IsOptional()
  @IsCalendarDate()
  readonly validUntil?: string | null;
}

// ─── Admin: parent accounts ──────────────────────────────────────────────

export class ParentListQueryDto extends PageQueryDto {
  @ApiPropertyOptional({ maxLength: 120, description: 'Name or email' })
  @IsOptional()
  @Trim()
  @IsString()
  @MaxLength(120)
  readonly q?: string;

  @ApiPropertyOptional({ enum: USER_STATUSES, enumName: 'UserStatus' })
  @IsOptional()
  @IsIn(USER_STATUSES)
  readonly status?: UserStatus;
}

export class ParentSummaryDto {
  @ApiProperty({ format: 'uuid' })
  readonly userId!: string;

  @ApiProperty({ example: 'Sample Parent One' })
  readonly fullName!: string;

  @ApiProperty({ example: 'sample.parent.one@example.com' })
  readonly email!: string;

  @ApiProperty({ type: String, nullable: true })
  readonly phoneE164!: string | null;

  @ApiProperty({ enum: USER_STATUSES, enumName: 'UserStatus' })
  readonly status!: UserStatus;

  @ApiProperty({ type: GuardianCountsDto })
  readonly links!: GuardianCountsDto;

  @ApiProperty({ type: String, format: 'date-time' })
  readonly createdAt!: Date;
}

export class ParentPageDto {
  @ApiProperty({ type: [ParentSummaryDto] })
  readonly items!: ParentSummaryDto[];

  @ApiProperty({ type: String, nullable: true })
  readonly nextCursor!: string | null;
}

export class ParentGuardianLinkDto {
  @ApiProperty({ format: 'uuid' })
  readonly id!: string;

  @ApiProperty({ enum: GUARDIAN_LINK_STATUSES, enumName: 'GuardianLinkStatus' })
  readonly status!: GuardianLinkStatus;

  @ApiProperty({ enum: GUARDIAN_RELATIONSHIPS, enumName: 'GuardianRelationship' })
  readonly relationship!: GuardianRelationship;

  @ApiProperty()
  readonly isPrimary!: boolean;

  @ApiProperty({ type: GuardianPermissionsDto })
  readonly permissions!: GuardianPermissionsDto;

  @ApiProperty({ type: LinkedPatientDto })
  readonly patient!: LinkedPatientDto;
}

export class ParentAccountDto extends ParentSummaryDto {
  @ApiProperty({ enum: LANGUAGES, enumName: 'Language' })
  readonly preferredLanguage!: Language;

  @ApiProperty()
  readonly emailVerified!: boolean;

  @ApiProperty({ type: String, format: 'date-time', nullable: true })
  readonly deactivatedAt!: Date | null;

  @ApiProperty({ type: [ParentGuardianLinkDto] })
  readonly guardianLinks!: ParentGuardianLinkDto[];
}
