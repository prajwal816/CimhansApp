import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  ArrayMaxSize,
  ArrayMinSize,
  ArrayUnique,
  IsArray,
  IsBoolean,
  IsEmail,
  IsIn,
  IsInt,
  IsOptional,
  IsString,
  Length,
  Matches,
  Max,
  MaxLength,
  Min,
} from 'class-validator';
import { CLINICAL_ACCESS_STATES, type ClinicalAccessState } from '../dashboards/therapist-dashboard.dto';
import { DIRECTORY_CATEGORIES } from '../accounts/bootstrap';
import {
  INVITATION_STATUSES,
  type InvitationStatus,
  STAFF_ACCOUNT_TYPES,
  type StaffAccountType,
} from '../accounts/invitations.dto';
import { CONSULTATION_MODES, type ConsultationMode } from '../clinic/clinic.dto';
import { LANGUAGES, type Language } from '../consents/consents.dto';
import { USER_STATUSES, type UserStatus } from '../permissions/roles.dto';
import { PageQueryDto } from '../../core/http/pagination';
import {
  E164_PHONE,
  IsCalendarDate,
  NotNullWhenGiven,
  QueryBoolean,
  Trim,
} from '../../core/http/dto-helpers';

export { DIRECTORY_CATEGORIES };
export type DirectoryCategory = (typeof DIRECTORY_CATEGORIES)[number];

export const EMPLOYMENT_STATUSES = ['active', 'on_leave', 'inactive'] as const;
export type EmploymentStatus = (typeof EMPLOYMENT_STATUSES)[number];

export const CREDENTIAL_TYPES = ['degree', 'registration', 'certification', 'license', 'other'] as const;
export type CredentialType = (typeof CREDENTIAL_TYPES)[number];

/** expired: verified, but its valid-until date has passed (computed, clinic time). */
export const CREDENTIAL_STATUSES = ['unverified', 'verified', 'rejected', 'expired'] as const;
export type CredentialStatus = (typeof CREDENTIAL_STATUSES)[number];

export const PROFILE_CHANGE_STATUSES = ['pending', 'approved', 'rejected', 'withdrawn'] as const;
export type ProfileChangeStatus = (typeof PROFILE_CHANGE_STATUSES)[number];

/** employee_profiles.employee_code and services.code, as the database checks them. */
export const EMPLOYEE_CODE = /^[A-Z0-9-]{2,20}$/;
export const SERVICE_CODE = /^[a-z0-9_]{2,60}$/;

/** A specialisation as families read it: plain words, 2–60 characters (text_items_valid). */
export const SpecializationList = () => (target: object, property: string) => {
  IsArray()(target, property);
  ArrayMaxSize(12)(target, property);
  ArrayUnique()(target, property);
  IsString({ each: true })(target, property);
  Length(2, 60, { each: true })(target, property);
  Matches(/^\S(.*\S)?$/, { each: true, message: 'each specialisation must not start or end with a space' })(
    target,
    property,
  );
};

/** Consultation languages: the clinic's languages (en, te, hi), at least one. */
export const LanguageList = () => (target: object, property: string) => {
  IsArray()(target, property);
  ArrayMinSize(1)(target, property);
  ArrayMaxSize(LANGUAGES.length)(target, property);
  ArrayUnique()(target, property);
  IsIn(LANGUAGES, { each: true })(target, property);
};

// ─── Shared parts ────────────────────────────────────────────────────────

export class ServiceRefDto {
  @ApiProperty({ example: 'speech_language_therapy' })
  readonly code!: string;

  @ApiProperty({ example: 'Speech and Language Therapy' })
  readonly name!: string;
}

export class EmployeeAccountDto {
  @ApiProperty({ format: 'uuid' })
  readonly userId!: string;

  @ApiProperty({ enum: STAFF_ACCOUNT_TYPES, enumName: 'StaffAccountType' })
  readonly accountType!: StaffAccountType;

  @ApiProperty({ enum: USER_STATUSES, enumName: 'UserStatus' })
  readonly status!: UserStatus;

  @ApiProperty({ type: [String], example: ['therapist'] })
  readonly roles!: string[];
}

export class EmployeeInvitationDto {
  @ApiProperty({ format: 'uuid' })
  readonly id!: string;

  @ApiProperty({ enum: INVITATION_STATUSES, enumName: 'InvitationStatus' })
  readonly status!: InvitationStatus;

  @ApiProperty({ example: 'therapist' })
  readonly roleKey!: string;

  @ApiProperty({ type: String, format: 'date-time' })
  readonly expiresAt!: Date;

  @ApiProperty({ type: String, format: 'date-time' })
  readonly createdAt!: Date;
}

export class CredentialCountsDto {
  @ApiProperty({ minimum: 0 })
  readonly verified!: number;

  @ApiProperty({ minimum: 0 })
  readonly unverified!: number;

  @ApiProperty({ minimum: 0 })
  readonly rejected!: number;

  @ApiProperty({ minimum: 0 })
  readonly expired!: number;
}

// ─── Admin list and detail ───────────────────────────────────────────────

export class EmployeeSummaryDto {
  @ApiProperty({ format: 'uuid' })
  readonly id!: string;

  @ApiProperty({ type: String, nullable: true, example: 'DEV-005' })
  readonly employeeCode!: string | null;

  @ApiProperty({ example: 'Sample Speech Therapist' })
  readonly fullName!: string;

  @ApiProperty({ example: 'Speech-Language Pathologist' })
  readonly designation!: string;

  @ApiProperty({ enum: DIRECTORY_CATEGORIES, enumName: 'DirectoryCategory' })
  readonly category!: DirectoryCategory;

  @ApiProperty()
  readonly isClinical!: boolean;

  @ApiProperty({ enum: EMPLOYMENT_STATUSES, enumName: 'EmploymentStatus' })
  readonly employmentStatus!: EmploymentStatus;

  @ApiProperty({
    type: EmployeeAccountDto,
    nullable: true,
    description: 'Null until an invitation is accepted',
  })
  readonly account!: EmployeeAccountDto | null;

  @ApiProperty({ type: EmployeeInvitationDto, nullable: true, description: 'The latest invitation, if any' })
  readonly invitation!: EmployeeInvitationDto | null;

  @ApiProperty({ type: CredentialCountsDto })
  readonly credentials!: CredentialCountsDto;

  @ApiProperty({ description: 'Shown in the directory (approved by an admin)' })
  readonly directoryPublished!: boolean;

  @ApiProperty({
    enum: CLINICAL_ACCESS_STATES,
    enumName: 'ClinicalAccessState',
    nullable: true,
    description: 'Null without a therapist profile (non-clinical staff)',
  })
  readonly clinicalAccess!: ClinicalAccessState | null;

  @ApiProperty({ type: [ServiceRefDto] })
  readonly services!: ServiceRefDto[];

  @ApiProperty({ description: 'A professional profile change waits for approval' })
  readonly pendingProfileChange!: boolean;
}

export class EmployeePageDto {
  @ApiProperty({ type: [EmployeeSummaryDto] })
  readonly items!: EmployeeSummaryDto[];

  @ApiProperty({ type: String, nullable: true })
  readonly nextCursor!: string | null;
}

export class CredentialDto {
  @ApiProperty({ format: 'uuid' })
  readonly id!: string;

  @ApiProperty({ enum: CREDENTIAL_TYPES, enumName: 'CredentialType' })
  readonly type!: CredentialType;

  @ApiProperty({ example: 'Sample degree in speech-language pathology' })
  readonly title!: string;

  @ApiProperty({ type: String, nullable: true })
  readonly issuingBody!: string | null;

  @ApiProperty({ type: String, nullable: true, description: 'Internal: never shown in the directory' })
  readonly credentialNumber!: string | null;

  @ApiProperty({ type: String, format: 'date', nullable: true })
  readonly validUntil!: string | null;

  @ApiProperty({ enum: CREDENTIAL_STATUSES, enumName: 'CredentialStatus' })
  readonly status!: CredentialStatus;

  @ApiProperty({ type: String, format: 'date-time', nullable: true })
  readonly verifiedAt!: Date | null;

  @ApiProperty({ type: String, nullable: true, example: 'Sample Clinic Admin' })
  readonly verifiedByName!: string | null;

  @ApiProperty({ description: 'Title and issuer appear in the directory (verified credentials only)' })
  readonly showInDirectory!: boolean;
}

export class EmployeeServiceDto extends ServiceRefDto {
  @ApiProperty()
  readonly isClinical!: boolean;
}

export class TherapistDetailsDto {
  @ApiProperty({ format: 'uuid' })
  readonly therapistProfileId!: string;

  @ApiProperty({ type: [String], example: ['Speech and language'] })
  readonly specializations!: string[];

  @ApiProperty({ type: [String], enum: CONSULTATION_MODES, enumName: 'ConsultationMode' })
  readonly consultationModes!: ConsultationMode[];

  @ApiProperty({ enum: CLINICAL_ACCESS_STATES, enumName: 'ClinicalAccessState' })
  readonly clinicalAccess!: ClinicalAccessState;

  @ApiProperty({ type: String, format: 'date-time', nullable: true })
  readonly clinicalAccessApprovedAt!: Date | null;

  @ApiProperty()
  readonly requiresSupervision!: boolean;

  @ApiProperty()
  readonly isSupervisor!: boolean;
}

export class ProfileValuesDto {
  @ApiProperty({ type: String, nullable: true })
  readonly bio!: string | null;

  @ApiProperty({ type: 'integer', nullable: true, minimum: 0, maximum: 70 })
  readonly experienceYears!: number | null;

  @ApiProperty({ type: [String], enum: LANGUAGES, enumName: 'Language' })
  readonly languages!: Language[];

  @ApiProperty({ type: [String] })
  readonly specializations!: string[];
}

export class ProfileChangeDto {
  @ApiProperty({ format: 'uuid' })
  readonly id!: string;

  @ApiProperty({ format: 'uuid' })
  readonly employeeProfileId!: string;

  @ApiProperty({ example: 'Sample Speech Therapist' })
  readonly employeeName!: string;

  @ApiProperty({ enum: PROFILE_CHANGE_STATUSES, enumName: 'ProfileChangeStatus' })
  readonly status!: ProfileChangeStatus;

  @ApiProperty({ type: ProfileValuesDto, description: 'What the therapist proposes' })
  readonly proposed!: ProfileValuesDto;

  @ApiProperty({ type: ProfileValuesDto, description: 'What families see now' })
  readonly current!: ProfileValuesDto;

  @ApiProperty({ type: String, format: 'date-time' })
  readonly submittedAt!: Date;

  @ApiProperty({ type: String, format: 'date-time', nullable: true })
  readonly reviewedAt!: Date | null;

  @ApiProperty({ type: String, nullable: true, description: 'Shown to the therapist' })
  readonly reviewNote!: string | null;
}

export class ProfileChangePageDto {
  @ApiProperty({ type: [ProfileChangeDto] })
  readonly items!: ProfileChangeDto[];

  @ApiProperty({ type: String, nullable: true })
  readonly nextCursor!: string | null;
}

export class EmployeeDto extends EmployeeSummaryDto {
  @ApiProperty({ minimum: 1, description: 'Send it back in If-Match to update' })
  readonly version!: number;

  @ApiProperty({ example: 'nizampet' })
  readonly branchCode!: string;

  @ApiProperty({ type: String, nullable: true, description: 'Internal: never shown to families' })
  readonly workEmail!: string | null;

  @ApiProperty({ type: String, nullable: true, description: 'Internal: never shown to families' })
  readonly workPhoneE164!: string | null;

  @ApiProperty({ type: String, format: 'date', nullable: true })
  readonly joinedOn!: string | null;

  @ApiProperty({ type: String, format: 'date', nullable: true })
  readonly leftOn!: string | null;

  @ApiProperty({ type: String, nullable: true })
  readonly bio!: string | null;

  @ApiProperty({ type: 'integer', nullable: true })
  readonly experienceYears!: number | null;

  @ApiProperty({ type: [String], enum: LANGUAGES, enumName: 'Language' })
  readonly languages!: Language[];

  @ApiProperty({ type: String, format: 'date-time', nullable: true })
  readonly directoryApprovedAt!: Date | null;

  @ApiProperty({ type: TherapistDetailsDto, nullable: true })
  readonly therapist!: TherapistDetailsDto | null;

  @ApiProperty({ type: [CredentialDto] })
  readonly credentialList!: CredentialDto[];

  @ApiProperty({ type: [EmployeeServiceDto] })
  readonly serviceList!: EmployeeServiceDto[];

  @ApiProperty({ type: [EmployeeInvitationDto], description: 'Newest first, at most 5' })
  readonly invitations!: EmployeeInvitationDto[];

  @ApiProperty({ type: ProfileChangeDto, nullable: true })
  readonly profileChange!: ProfileChangeDto | null;
}

export class EmployeeListQueryDto extends PageQueryDto {
  @ApiPropertyOptional({ maxLength: 120, description: 'Name or employee code' })
  @IsOptional()
  @Trim()
  @IsString()
  @MaxLength(120)
  readonly q?: string;

  @ApiPropertyOptional({ enum: DIRECTORY_CATEGORIES, enumName: 'DirectoryCategory' })
  @IsOptional()
  @IsIn(DIRECTORY_CATEGORIES)
  readonly category?: DirectoryCategory;

  @ApiPropertyOptional({ enum: EMPLOYMENT_STATUSES, enumName: 'EmploymentStatus' })
  @IsOptional()
  @IsIn(EMPLOYMENT_STATUSES)
  readonly employmentStatus?: EmploymentStatus;

  @ApiPropertyOptional({ type: Boolean })
  @IsOptional()
  @QueryBoolean()
  @IsBoolean()
  readonly isClinical?: boolean;

  @ApiPropertyOptional({ type: Boolean, description: 'Shown in the directory or not' })
  @IsOptional()
  @QueryBoolean()
  @IsBoolean()
  readonly published?: boolean;

  @ApiPropertyOptional({ example: 'speech_language_therapy' })
  @IsOptional()
  @Matches(SERVICE_CODE)
  readonly serviceCode?: string;
}

// ─── Admin writes ────────────────────────────────────────────────────────

export class CreateEmployeeDto {
  @ApiProperty({ maxLength: 120, example: 'Sample New Therapist' })
  @Trim()
  @IsString()
  @Length(1, 120)
  readonly fullName!: string;

  @ApiProperty({ maxLength: 120, example: 'Occupational Therapist' })
  @Trim()
  @IsString()
  @Length(2, 120)
  readonly designation!: string;

  @ApiProperty({ enum: DIRECTORY_CATEGORIES, enumName: 'DirectoryCategory' })
  @IsIn(DIRECTORY_CATEGORIES)
  readonly category!: DirectoryCategory;

  @ApiProperty({ description: 'Clinical staff can be given a therapist account and clinical access later' })
  @IsBoolean()
  readonly isClinical!: boolean;

  @ApiPropertyOptional({ example: 'EMP-010' })
  @IsOptional()
  @Trim()
  @Matches(EMPLOYEE_CODE, { message: 'employeeCode must be 2–20 capital letters, digits or hyphens' })
  readonly employeeCode?: string;

  @ApiPropertyOptional({ maxLength: 254, example: 'sample.work@example.com' })
  @IsOptional()
  @Trim()
  @IsEmail()
  @MaxLength(254)
  readonly workEmail?: string;

  @ApiPropertyOptional({ example: '+15555550123' })
  @IsOptional()
  @Matches(E164_PHONE, { message: 'workPhoneE164 must be a phone number in international form' })
  readonly workPhoneE164?: string;

  @ApiPropertyOptional({ type: String, format: 'date' })
  @IsOptional()
  @IsCalendarDate()
  readonly joinedOn?: string;

  @ApiProperty({ type: [String], enum: LANGUAGES, enumName: 'Language' })
  @LanguageList()
  readonly languages!: Language[];

  @ApiPropertyOptional({ maxLength: 2000 })
  @IsOptional()
  @Trim()
  @IsString()
  @MaxLength(2000)
  readonly bio?: string;

  @ApiPropertyOptional({ type: 'integer', minimum: 0, maximum: 70 })
  @IsOptional()
  @IsInt()
  @Min(0)
  @Max(70)
  readonly experienceYears?: number;

  @ApiPropertyOptional({
    example: 'nizampet',
    description: 'Needed only when the clinic has several branches',
  })
  @IsOptional()
  @Matches(/^[a-z0-9-]{2,32}$/)
  readonly branchCode?: string;
}

/** Leave a field out to keep it; null clears a field that may be empty. */
export class UpdateEmployeeDto {
  @ApiPropertyOptional({ maxLength: 120 })
  @NotNullWhenGiven()
  @Trim()
  @IsString()
  @Length(1, 120)
  readonly fullName?: string;

  @ApiPropertyOptional({ maxLength: 120 })
  @NotNullWhenGiven()
  @Trim()
  @IsString()
  @Length(2, 120)
  readonly designation?: string;

  @ApiPropertyOptional({ enum: DIRECTORY_CATEGORIES, enumName: 'DirectoryCategory' })
  @NotNullWhenGiven()
  @IsIn(DIRECTORY_CATEGORIES)
  readonly category?: DirectoryCategory;

  @ApiPropertyOptional({ description: 'Only false → true: a clinical employee stays clinical' })
  @NotNullWhenGiven()
  @IsBoolean()
  readonly isClinical?: boolean;

  @ApiPropertyOptional({ type: String, nullable: true })
  @IsOptional()
  @Trim()
  @Matches(EMPLOYEE_CODE, { message: 'employeeCode must be 2–20 capital letters, digits or hyphens' })
  readonly employeeCode?: string | null;

  @ApiPropertyOptional({ type: String, nullable: true })
  @IsOptional()
  @Trim()
  @IsEmail()
  @MaxLength(254)
  readonly workEmail?: string | null;

  @ApiPropertyOptional({ type: String, nullable: true })
  @IsOptional()
  @Matches(E164_PHONE, { message: 'workPhoneE164 must be a phone number in international form' })
  readonly workPhoneE164?: string | null;

  @ApiPropertyOptional({ type: String, format: 'date', nullable: true })
  @IsOptional()
  @IsCalendarDate()
  readonly joinedOn?: string | null;

  @ApiPropertyOptional({ type: [String], enum: LANGUAGES, enumName: 'Language' })
  @NotNullWhenGiven()
  @LanguageList()
  readonly languages?: Language[];

  @ApiPropertyOptional({ type: String, nullable: true, maxLength: 2000 })
  @IsOptional()
  @Trim()
  @IsString()
  @MaxLength(2000)
  readonly bio?: string | null;

  @ApiPropertyOptional({ type: 'integer', nullable: true, minimum: 0, maximum: 70 })
  @IsOptional()
  @IsInt()
  @Min(0)
  @Max(70)
  readonly experienceYears?: number | null;

  @ApiPropertyOptional({ type: [String], description: 'Therapist profiles only' })
  @NotNullWhenGiven()
  @SpecializationList()
  readonly specializations?: string[];

  @ApiPropertyOptional({ type: [String], enum: CONSULTATION_MODES, enumName: 'ConsultationMode' })
  @NotNullWhenGiven()
  @IsArray()
  @ArrayMinSize(1)
  @ArrayUnique()
  @IsIn(CONSULTATION_MODES, { each: true })
  readonly consultationModes?: ConsultationMode[];
}

export class SetEmploymentDto {
  @ApiProperty({ enum: EMPLOYMENT_STATUSES, enumName: 'EmploymentStatus' })
  @IsIn(EMPLOYMENT_STATUSES)
  readonly status!: EmploymentStatus;

  @ApiPropertyOptional({
    type: String,
    format: 'date',
    description: 'For inactive: the last day (default today)',
  })
  @IsOptional()
  @IsCalendarDate()
  readonly leftOn?: string;
}

export class SetEmployeeServicesDto {
  @ApiProperty({ type: [String], example: ['speech_language_therapy'], description: 'The complete list' })
  @IsArray()
  @ArrayMaxSize(40)
  @ArrayUnique()
  @Matches(SERVICE_CODE, { each: true })
  readonly serviceCodes!: string[];
}

export class CreateCredentialDto {
  @ApiProperty({ enum: CREDENTIAL_TYPES, enumName: 'CredentialType' })
  @IsIn(CREDENTIAL_TYPES)
  readonly type!: CredentialType;

  @ApiProperty({ maxLength: 200 })
  @Trim()
  @IsString()
  @Length(2, 200)
  readonly title!: string;

  @ApiPropertyOptional({ maxLength: 200 })
  @IsOptional()
  @Trim()
  @IsString()
  @MaxLength(200)
  readonly issuingBody?: string;

  @ApiPropertyOptional({ maxLength: 80 })
  @IsOptional()
  @Trim()
  @IsString()
  @MaxLength(80)
  readonly credentialNumber?: string;

  @ApiPropertyOptional({ type: String, format: 'date' })
  @IsOptional()
  @IsCalendarDate()
  readonly validUntil?: string;
}

/** Any change makes the credential unverified again and takes it out of the directory. */
export class UpdateCredentialDto {
  @ApiPropertyOptional({ enum: CREDENTIAL_TYPES, enumName: 'CredentialType' })
  @NotNullWhenGiven()
  @IsIn(CREDENTIAL_TYPES)
  readonly type?: CredentialType;

  @ApiPropertyOptional({ maxLength: 200 })
  @NotNullWhenGiven()
  @Trim()
  @IsString()
  @Length(2, 200)
  readonly title?: string;

  @ApiPropertyOptional({ type: String, nullable: true, maxLength: 200 })
  @IsOptional()
  @Trim()
  @IsString()
  @MaxLength(200)
  readonly issuingBody?: string | null;

  @ApiPropertyOptional({ type: String, nullable: true, maxLength: 80 })
  @IsOptional()
  @Trim()
  @IsString()
  @MaxLength(80)
  readonly credentialNumber?: string | null;

  @ApiPropertyOptional({ type: String, format: 'date', nullable: true })
  @IsOptional()
  @IsCalendarDate()
  readonly validUntil?: string | null;
}

export class VerifyCredentialDto {
  @ApiProperty({ description: 'Show its title and issuer in the directory' })
  @IsBoolean()
  readonly showInDirectory!: boolean;
}

export class ProfileChangeListQueryDto extends PageQueryDto {
  @ApiPropertyOptional({ enum: PROFILE_CHANGE_STATUSES, enumName: 'ProfileChangeStatus', default: 'pending' })
  @IsOptional()
  @IsIn(PROFILE_CHANGE_STATUSES)
  readonly status?: ProfileChangeStatus;
}

export class RejectProfileChangeDto {
  @ApiProperty({ maxLength: 500, description: 'Shown to the therapist' })
  @Trim()
  @IsString()
  @Length(1, 500)
  readonly note!: string;
}

// ─── The therapist's own professional profile (THR-12) ───────────────────

export class OwnProfileDecisionDto {
  @ApiProperty({ enum: ['approved', 'rejected'], enumName: 'ProfileDecision' })
  readonly status!: 'approved' | 'rejected';

  @ApiProperty({ type: String, format: 'date-time' })
  readonly reviewedAt!: Date;

  @ApiProperty({ type: String, nullable: true })
  readonly reviewNote!: string | null;
}

export class OwnProfileChangeDto {
  @ApiProperty({ format: 'uuid' })
  readonly id!: string;

  @ApiProperty({ type: String, format: 'date-time' })
  readonly submittedAt!: Date;

  @ApiProperty({ type: ProfileValuesDto })
  readonly proposed!: ProfileValuesDto;
}

export class OwnProfessionalProfileDto {
  @ApiProperty({ format: 'uuid' })
  readonly employeeProfileId!: string;

  @ApiProperty({ example: 'Sample Speech Therapist' })
  readonly fullName!: string;

  @ApiProperty({ example: 'Speech-Language Pathologist' })
  readonly designation!: string;

  @ApiProperty({ enum: DIRECTORY_CATEGORIES, enumName: 'DirectoryCategory' })
  readonly category!: DirectoryCategory;

  @ApiProperty({ description: 'Families can find the profile in the directory' })
  readonly directoryPublished!: boolean;

  @ApiProperty({ type: ProfileValuesDto, description: 'What families see now' })
  readonly current!: ProfileValuesDto;

  @ApiProperty({ type: OwnProfileChangeDto, nullable: true, description: 'Waiting for approval' })
  readonly pendingChange!: OwnProfileChangeDto | null;

  @ApiProperty({
    type: OwnProfileDecisionDto,
    nullable: true,
    description: 'The latest decision on a change',
  })
  readonly lastDecision!: OwnProfileDecisionDto | null;
}

/** A complete proposal: fields left out keep their current approved values. */
export class ProposeProfileChangeDto {
  @ApiPropertyOptional({ type: String, nullable: true, maxLength: 2000 })
  @IsOptional()
  @Trim()
  @IsString()
  @MaxLength(2000)
  readonly bio?: string | null;

  @ApiPropertyOptional({ type: 'integer', nullable: true, minimum: 0, maximum: 70 })
  @IsOptional()
  @IsInt()
  @Min(0)
  @Max(70)
  readonly experienceYears?: number | null;

  @ApiPropertyOptional({ type: [String], enum: LANGUAGES, enumName: 'Language' })
  @NotNullWhenGiven()
  @LanguageList()
  readonly languages?: Language[];

  @ApiPropertyOptional({ type: [String] })
  @NotNullWhenGiven()
  @SpecializationList()
  readonly specializations?: string[];
}

// ─── Directory (every account type) ──────────────────────────────────────

export class DirectoryCredentialDto {
  @ApiProperty({ example: 'Sample degree in speech-language pathology' })
  readonly title!: string;

  @ApiProperty({ type: String, nullable: true })
  readonly issuingBody!: string | null;
}

/**
 * An approved directory profile. Never contains contact details, employee codes, credential
 * numbers, addresses or unapproved changes (COM-08).
 */
export class DirectoryEmployeeDto {
  @ApiProperty({ format: 'uuid' })
  readonly id!: string;

  @ApiProperty({ example: 'Sample Speech Therapist' })
  readonly displayName!: string;

  @ApiProperty({ example: 'Speech-Language Pathologist' })
  readonly designation!: string;

  @ApiProperty({ enum: DIRECTORY_CATEGORIES, enumName: 'DirectoryCategory' })
  readonly category!: DirectoryCategory;

  @ApiProperty()
  readonly isClinical!: boolean;

  @ApiProperty({ type: String, nullable: true })
  readonly bio!: string | null;

  @ApiProperty({ type: 'integer', nullable: true })
  readonly experienceYears!: number | null;

  @ApiProperty({ type: [String], enum: LANGUAGES, enumName: 'Language' })
  readonly languages!: Language[];

  @ApiProperty({ type: [String] })
  readonly specializations!: string[];

  @ApiProperty({ type: [String], enum: CONSULTATION_MODES, enumName: 'ConsultationMode' })
  readonly consultationModes!: ConsultationMode[];

  @ApiProperty({ type: [ServiceRefDto] })
  readonly services!: ServiceRefDto[];

  @ApiProperty({ type: [DirectoryCredentialDto] })
  readonly credentials!: DirectoryCredentialDto[];
}

export class DirectoryPageDto {
  @ApiProperty({ type: [DirectoryEmployeeDto] })
  readonly items!: DirectoryEmployeeDto[];

  @ApiProperty({ type: String, nullable: true })
  readonly nextCursor!: string | null;
}

export class DirectoryFiltersDto {
  @ApiProperty({ type: [String], description: 'Specialisations of listed profiles' })
  readonly specializations!: string[];

  @ApiProperty({ type: [ServiceRefDto], description: 'Services listed profiles offer' })
  readonly services!: ServiceRefDto[];

  @ApiProperty({ type: [String], enum: LANGUAGES, enumName: 'Language' })
  readonly languages!: Language[];
}

export class DirectoryQueryDto extends PageQueryDto {
  @ApiPropertyOptional({ maxLength: 120, description: 'Part of the name' })
  @IsOptional()
  @Trim()
  @IsString()
  @MaxLength(120)
  readonly q?: string;

  @ApiPropertyOptional({ maxLength: 60 })
  @IsOptional()
  @Trim()
  @IsString()
  @Length(2, 60)
  readonly specialization?: string;

  @ApiPropertyOptional({ example: 'speech_language_therapy' })
  @IsOptional()
  @Matches(SERVICE_CODE)
  readonly serviceCode?: string;

  @ApiPropertyOptional({ enum: LANGUAGES, enumName: 'Language' })
  @IsOptional()
  @IsIn(LANGUAGES)
  readonly language?: Language;
}
