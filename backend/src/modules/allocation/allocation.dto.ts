import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { IsIn, IsOptional, IsString, IsUUID, Length, Matches, MaxLength } from 'class-validator';
import { LANGUAGES, type Language } from '../consents/consents.dto';
import { CLINICAL_ACCESS_STATES, type ClinicalAccessState } from '../dashboards/therapist-dashboard.dto';
import {
  EMPLOYMENT_STATUSES,
  type EmploymentStatus,
  SERVICE_CODE,
  ServiceRefDto,
} from '../employees/employees.dto';
import {
  ASSIGNMENT_ROLES,
  type AssignmentRole,
  GUARDIAN_RELATIONSHIPS,
  type GuardianRelationship,
  PATIENT_STATUSES,
  type PatientStatus,
} from '../families/families.dto';
import { USER_STATUSES, type UserStatus } from '../permissions/roles.dto';
import { PageQueryDto } from '../../core/http/pagination';
import { IsCalendarDate, Trim } from '../../core/http/dto-helpers';

export const APPROVAL_METHODS = ['clinical_director', 'bootstrap'] as const;
export type ApprovalMethod = (typeof APPROVAL_METHODS)[number];

export const ASSIGNMENT_STATUSES = ['active', 'ended'] as const;
export type AssignmentStatus = (typeof ASSIGNMENT_STATUSES)[number];

// ─── Clinical access (clinical director) ─────────────────────────────────

export class ClinicalAccessQueryDto extends PageQueryDto {
  @ApiPropertyOptional({ maxLength: 120, description: 'Name' })
  @IsOptional()
  @Trim()
  @IsString()
  @MaxLength(120)
  readonly q?: string;

  @ApiPropertyOptional({ enum: CLINICAL_ACCESS_STATES, enumName: 'ClinicalAccessState' })
  @IsOptional()
  @IsIn(CLINICAL_ACCESS_STATES)
  readonly state?: ClinicalAccessState;
}

export class TherapistAccountDto {
  @ApiProperty({ format: 'uuid' })
  readonly userId!: string;

  @ApiProperty({ enum: USER_STATUSES, enumName: 'UserStatus' })
  readonly status!: UserStatus;

  @ApiProperty({
    type: [String],
    example: ['therapist'],
    description: 'Role keys of the account, for the clinical role grants of the clinical director',
  })
  readonly roles!: string[];
}

export class ClinicalAccessEntryDto {
  @ApiProperty({ format: 'uuid' })
  readonly therapistProfileId!: string;

  @ApiProperty({ format: 'uuid' })
  readonly employeeId!: string;

  @ApiProperty({ example: 'Sample Speech Therapist' })
  readonly fullName!: string;

  @ApiProperty({ example: 'Speech and Language Pathologist' })
  readonly designation!: string;

  @ApiProperty({ enum: EMPLOYMENT_STATUSES, enumName: 'EmploymentStatus' })
  readonly employmentStatus!: EmploymentStatus;

  @ApiProperty({
    type: TherapistAccountDto,
    nullable: true,
    description: 'Null until the invitation is accepted',
  })
  readonly account!: TherapistAccountDto | null;

  @ApiProperty({ enum: CLINICAL_ACCESS_STATES, enumName: 'ClinicalAccessState' })
  readonly state!: ClinicalAccessState;

  @ApiProperty({ enum: APPROVAL_METHODS, enumName: 'ClinicalAccessApprovalMethod', nullable: true })
  readonly approvalMethod!: ApprovalMethod | null;

  @ApiProperty({ type: String, format: 'date-time', nullable: true })
  readonly approvedAt!: Date | null;

  @ApiProperty({ type: String, nullable: true, description: 'Null for the bootstrap approval' })
  readonly approvedBy!: string | null;

  @ApiProperty({ type: String, format: 'date-time', nullable: true })
  readonly revokedAt!: Date | null;

  @ApiProperty({ type: 'integer' })
  readonly activeAssignments!: number;

  @ApiProperty({ description: 'The caller: nobody approves or revokes their own access' })
  readonly isSelf!: boolean;
}

export class ClinicalAccessPageDto {
  @ApiProperty({ type: [ClinicalAccessEntryDto] })
  readonly items!: ClinicalAccessEntryDto[];

  @ApiProperty({ type: String, nullable: true })
  readonly nextCursor!: string | null;
}

// ─── Allocation (assignments.manage) ─────────────────────────────────────

export class AllocatableTherapistQueryDto extends PageQueryDto {
  @ApiPropertyOptional({
    example: 'speech_language_therapy',
    description: 'Therapists offering this service',
  })
  @IsOptional()
  @Matches(SERVICE_CODE)
  readonly serviceCode?: string;

  @ApiPropertyOptional({ maxLength: 120, description: 'Name' })
  @IsOptional()
  @Trim()
  @IsString()
  @MaxLength(120)
  readonly q?: string;
}

/** A therapist who can take assignments: active therapist account, approved clinical access. */
export class AllocatableTherapistDto {
  @ApiProperty({ format: 'uuid' })
  readonly therapistProfileId!: string;

  @ApiProperty({ format: 'uuid' })
  readonly employeeId!: string;

  @ApiProperty({ example: 'Sample Speech Therapist' })
  readonly fullName!: string;

  @ApiProperty()
  readonly designation!: string;

  @ApiProperty({ enum: EMPLOYMENT_STATUSES, enumName: 'EmploymentStatus' })
  readonly employmentStatus!: EmploymentStatus;

  @ApiProperty()
  readonly acceptsNewPatients!: boolean;

  @ApiProperty({ type: [ServiceRefDto], description: 'Active services the therapist offers' })
  readonly services!: ServiceRefDto[];

  @ApiProperty({ type: 'integer', description: 'Current assignments' })
  readonly activeAssignments!: number;
}

export class AllocatableTherapistPageDto {
  @ApiProperty({ type: [AllocatableTherapistDto] })
  readonly items!: AllocatableTherapistDto[];

  @ApiProperty({ type: String, nullable: true })
  readonly nextCursor!: string | null;
}

export class AssignmentQueryDto extends PageQueryDto {
  @ApiPropertyOptional({ format: 'uuid' })
  @IsOptional()
  @IsUUID()
  readonly patientId?: string;

  @ApiPropertyOptional({ format: 'uuid' })
  @IsOptional()
  @IsUUID()
  readonly therapistProfileId?: string;

  @ApiPropertyOptional({ example: 'speech_language_therapy' })
  @IsOptional()
  @Matches(SERVICE_CODE)
  readonly serviceCode?: string;

  @ApiPropertyOptional({ enum: ASSIGNMENT_STATUSES, enumName: 'AssignmentStatus' })
  @IsOptional()
  @IsIn(ASSIGNMENT_STATUSES)
  readonly status?: AssignmentStatus;
}

export class AssignmentPatientDto {
  @ApiProperty({ format: 'uuid' })
  readonly id!: string;

  @ApiProperty({ example: 'Sample Child One' })
  readonly displayName!: string;

  @ApiProperty({ type: String, nullable: true })
  readonly patientNumber!: string | null;

  @ApiProperty({ enum: PATIENT_STATUSES, enumName: 'PatientStatus' })
  readonly status!: PatientStatus;
}

export class AssignmentTherapistDto {
  @ApiProperty({ format: 'uuid' })
  readonly therapistProfileId!: string;

  @ApiProperty({ example: 'Sample Speech Therapist' })
  readonly name!: string;

  @ApiProperty()
  readonly designation!: string;
}

export class AssignmentDto {
  @ApiProperty({ format: 'uuid' })
  readonly id!: string;

  @ApiProperty({ enum: ASSIGNMENT_STATUSES, enumName: 'AssignmentStatus' })
  readonly status!: AssignmentStatus;

  @ApiProperty({ enum: ASSIGNMENT_ROLES, enumName: 'AssignmentRole' })
  readonly role!: AssignmentRole;

  @ApiProperty({ type: String, format: 'date' })
  readonly startsOn!: string;

  @ApiProperty({ type: String, format: 'date', nullable: true })
  readonly endsOn!: string | null;

  @ApiProperty({ type: String, nullable: true })
  readonly endReason!: string | null;

  @ApiProperty({ type: AssignmentPatientDto })
  readonly patient!: AssignmentPatientDto;

  @ApiProperty({ type: AssignmentTherapistDto })
  readonly therapist!: AssignmentTherapistDto;

  @ApiProperty({ type: ServiceRefDto, nullable: true })
  readonly service!: ServiceRefDto | null;

  @ApiProperty({ example: 'Sample Clinic Admin' })
  readonly assignedBy!: string;

  @ApiProperty({ type: String, format: 'date-time' })
  readonly assignedAt!: Date;

  @ApiProperty({ type: String, nullable: true })
  readonly endedBy!: string | null;
}

export class AssignmentPageDto {
  @ApiProperty({ type: [AssignmentDto] })
  readonly items!: AssignmentDto[];

  @ApiProperty({ type: String, nullable: true })
  readonly nextCursor!: string | null;
}

export class CreateAssignmentDto {
  @ApiProperty({ format: 'uuid' })
  @IsUUID()
  readonly patientId!: string;

  @ApiProperty({ format: 'uuid' })
  @IsUUID()
  readonly therapistProfileId!: string;

  @ApiProperty({ example: 'speech_language_therapy' })
  @Matches(SERVICE_CODE)
  readonly serviceCode!: string;

  @ApiPropertyOptional({ enum: ASSIGNMENT_ROLES, enumName: 'AssignmentRole', default: 'primary' })
  @IsOptional()
  @IsIn(ASSIGNMENT_ROLES)
  readonly role?: AssignmentRole;

  @ApiPropertyOptional({ type: String, format: 'date', description: 'Today (default) or later' })
  @IsOptional()
  @IsCalendarDate()
  readonly startsOn?: string;
}

export class EndAssignmentDto {
  @ApiProperty({ minLength: 5, maxLength: 500 })
  @Trim()
  @IsString()
  @Length(5, 500)
  readonly reason!: string;
}

export class TransferAssignmentDto {
  @ApiProperty({ format: 'uuid', description: 'The therapist who continues' })
  @IsUUID()
  readonly therapistProfileId!: string;

  @ApiProperty({ minLength: 5, maxLength: 500, description: 'Recorded on the ended assignment' })
  @Trim()
  @IsString()
  @Length(5, 500)
  readonly reason!: string;

  @ApiPropertyOptional({
    enum: ASSIGNMENT_ROLES,
    enumName: 'AssignmentRole',
    description: 'Default: unchanged',
  })
  @IsOptional()
  @IsIn(ASSIGNMENT_ROLES)
  readonly role?: AssignmentRole;
}

export class TransferResultDto {
  @ApiProperty({ type: AssignmentDto })
  readonly ended!: AssignmentDto;

  @ApiProperty({ type: AssignmentDto })
  readonly created!: AssignmentDto;
}

// ─── My Patients (therapists) ────────────────────────────────────────────

export class TherapistPatientQueryDto extends PageQueryDto {
  @ApiPropertyOptional({ maxLength: 120, description: 'Name or patient number' })
  @IsOptional()
  @Trim()
  @IsString()
  @MaxLength(120)
  readonly q?: string;

  @ApiPropertyOptional({ example: 'speech_language_therapy' })
  @IsOptional()
  @Matches(SERVICE_CODE)
  readonly serviceCode?: string;
}

export class TherapistPatientSummaryDto {
  @ApiProperty({ format: 'uuid' })
  readonly patientId!: string;

  @ApiProperty({ example: 'Sample Child One' })
  readonly displayName!: string;

  @ApiProperty({ type: String, format: 'date' })
  readonly dateOfBirth!: string;

  @ApiProperty({ type: String, nullable: true })
  readonly patientNumber!: string | null;

  @ApiProperty({ enum: PATIENT_STATUSES, enumName: 'PatientStatus' })
  readonly status!: PatientStatus;

  @ApiProperty({ type: [ServiceRefDto], description: "The caller's current assignments' services" })
  readonly services!: ServiceRefDto[];

  @ApiProperty({ type: [String], enum: ASSIGNMENT_ROLES, enumName: 'AssignmentRole' })
  readonly roles!: AssignmentRole[];

  @ApiProperty({ type: String, format: 'date', description: 'Start of the earliest current assignment' })
  readonly assignedSince!: string;
}

export class TherapistPatientPageDto {
  @ApiProperty({
    enum: CLINICAL_ACCESS_STATES,
    enumName: 'ClinicalAccessState',
    description: 'Patients are listed only while it is approved',
  })
  readonly clinicalAccess!: ClinicalAccessState;

  @ApiProperty({ type: [TherapistPatientSummaryDto] })
  readonly items!: TherapistPatientSummaryDto[];

  @ApiProperty({ type: String, nullable: true })
  readonly nextCursor!: string | null;
}

export class PatientCareTeamEntryDto {
  @ApiProperty({ example: 'Sample Speech Therapist' })
  readonly therapistName!: string;

  @ApiProperty()
  readonly designation!: string;

  @ApiProperty({ enum: ASSIGNMENT_ROLES, enumName: 'AssignmentRole' })
  readonly role!: AssignmentRole;

  @ApiProperty({ type: ServiceRefDto, nullable: true })
  readonly service!: ServiceRefDto | null;

  @ApiProperty({ type: String, format: 'date' })
  readonly startsOn!: string;

  @ApiProperty({ description: "The caller's own assignment" })
  readonly isMe!: boolean;
}

/** A verified guardian; email and phone only where the link allows messaging (THR-03). */
export class PatientGuardianContactDto {
  @ApiProperty({ example: 'Sample Parent One' })
  readonly name!: string;

  @ApiProperty({ enum: GUARDIAN_RELATIONSHIPS, enumName: 'GuardianRelationship' })
  readonly relationship!: GuardianRelationship;

  @ApiProperty()
  readonly isPrimary!: boolean;

  @ApiProperty()
  readonly canMessage!: boolean;

  @ApiProperty({ type: String, nullable: true })
  readonly email!: string | null;

  @ApiProperty({ type: String, nullable: true })
  readonly phoneE164!: string | null;
}

/**
 * THR-03 as far as M04 goes: the profile, the care team and the guardians. Appointments (M05),
 * plans, activities, submissions, notes and reports (M06) and messages (M07) follow.
 */
export class TherapistPatientOverviewDto {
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

  @ApiProperty({ type: String, nullable: true })
  readonly patientNumber!: string | null;

  @ApiProperty({ enum: PATIENT_STATUSES, enumName: 'PatientStatus' })
  readonly status!: PatientStatus;

  @ApiProperty({ example: 'CIMHANS Nizampet' })
  readonly branchName!: string;

  @ApiProperty({ type: [ServiceRefDto], description: "The services of the caller's assignments" })
  readonly myServices!: ServiceRefDto[];

  @ApiProperty({ type: [PatientCareTeamEntryDto] })
  readonly careTeam!: PatientCareTeamEntryDto[];

  @ApiProperty({ type: [PatientGuardianContactDto] })
  readonly guardians!: PatientGuardianContactDto[];
}
