import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { Type } from 'class-transformer';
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
  IsUrl,
  Length,
  Matches,
  Max,
  MaxLength,
  Min,
  ValidateNested,
} from 'class-validator';
import { LANGUAGES, type Language } from '../consents/consents.dto';
import {
  CONSULTATION_MODES,
  type ConsultationMode,
  OpeningHoursDto,
  SERVICE_DIVISIONS,
  type ServiceDivision,
} from '../clinic/clinic.dto';
import { SERVICE_CODE } from '../employees/employees.dto';
import {
  E164_PHONE,
  IsCalendarDate,
  NotNullWhenGiven,
  QueryBoolean,
  Trim,
} from '../../core/http/dto-helpers';

const BRANCH_CODE = /^[a-z0-9-]{2,32}$/;
const CLOCK_TIME = /^([01][0-9]|2[0-3]):[0-5][0-9]$/;
/** ₹10,00,000 in paise: an input bound, not a clinic fee. */
const MAX_FEE_PAISE = 100_000_000;

const ModeList = () => (target: object, property: string) => {
  IsArray()(target, property);
  ArrayMinSize(1)(target, property);
  ArrayUnique()(target, property);
  IsIn(CONSULTATION_MODES, { each: true })(target, property);
};

// ─── Services (services.manage) ──────────────────────────────────────────

export class AdminServiceQueryDto {
  @ApiPropertyOptional({ enum: SERVICE_DIVISIONS, enumName: 'ServiceDivision' })
  @IsOptional()
  @IsIn(SERVICE_DIVISIONS)
  readonly division?: ServiceDivision;

  @ApiPropertyOptional({ type: Boolean })
  @IsOptional()
  @QueryBoolean()
  @IsBoolean()
  readonly isActive?: boolean;

  @ApiPropertyOptional({ maxLength: 120, description: 'Name or code' })
  @IsOptional()
  @Trim()
  @IsString()
  @MaxLength(120)
  readonly q?: string;
}

/** A service as the clinic configures it. Durations and fees stay empty until CIMHANS sets them (D5). */
export class AdminServiceDto {
  @ApiProperty({ format: 'uuid' })
  readonly id!: string;

  @ApiProperty({ type: 'integer', description: 'Send as If-Match to update' })
  readonly version!: number;

  @ApiProperty({ example: 'speech_language_therapy' })
  readonly code!: string;

  @ApiProperty({ enum: SERVICE_DIVISIONS, enumName: 'ServiceDivision' })
  readonly division!: ServiceDivision;

  @ApiProperty({ example: 'Speech and Language Therapy' })
  readonly name!: string;

  @ApiProperty({ type: String, nullable: true })
  readonly description!: string | null;

  @ApiProperty({ description: 'Clinical services can be assigned and booked; programmes cannot' })
  readonly isClinical!: boolean;

  @ApiProperty()
  readonly isActive!: boolean;

  @ApiProperty({ type: [String], enum: CONSULTATION_MODES, enumName: 'ConsultationMode' })
  readonly consultationModes!: ConsultationMode[];

  @ApiProperty({ type: 'integer', nullable: true, minimum: 5, maximum: 480 })
  readonly defaultDurationMinutes!: number | null;

  @ApiProperty({
    type: 'integer',
    nullable: true,
    description: 'Integer paise; null = confirmed by the clinic (D5)',
  })
  readonly feePaise!: number | null;

  @ApiProperty()
  readonly bookableByParent!: boolean;

  @ApiProperty()
  readonly bookableForProspective!: boolean;

  @ApiProperty({ type: 'integer' })
  readonly sortOrder!: number;

  @ApiProperty({ type: 'integer', description: 'Active employees offering the service' })
  readonly offeredBy!: number;

  @ApiProperty({ type: 'integer' })
  readonly activeAssignments!: number;

  @ApiProperty({ description: 'Clinical, active and with a duration: parent booking may be turned on' })
  readonly readyForParentBooking!: boolean;
}

export class AdminServiceListDto {
  @ApiProperty({ type: [AdminServiceDto] })
  readonly items!: AdminServiceDto[];
}

export class CreateServiceDto {
  @ApiProperty({ example: 'sample_new_service' })
  @Matches(SERVICE_CODE, { message: 'code must be 2–60 lower-case letters, digits or underscores' })
  readonly code!: string;

  @ApiProperty({ enum: SERVICE_DIVISIONS, enumName: 'ServiceDivision' })
  @IsIn(SERVICE_DIVISIONS)
  readonly division!: ServiceDivision;

  @ApiProperty({ maxLength: 120 })
  @Trim()
  @IsString()
  @Length(2, 120)
  readonly name!: string;

  @ApiPropertyOptional({ maxLength: 2000 })
  @IsOptional()
  @Trim()
  @IsString()
  @Length(1, 2000)
  readonly description?: string;

  @ApiProperty()
  @IsBoolean()
  readonly isClinical!: boolean;

  @ApiPropertyOptional({
    type: [String],
    enum: CONSULTATION_MODES,
    enumName: 'ConsultationMode',
    default: ['in_person'],
  })
  @IsOptional()
  @ModeList()
  readonly consultationModes?: ConsultationMode[];

  @ApiPropertyOptional({ type: 'integer', minimum: 5, maximum: 480 })
  @IsOptional()
  @IsInt()
  @Min(5)
  @Max(480)
  readonly defaultDurationMinutes?: number;

  @ApiPropertyOptional({ type: 'integer', minimum: 0, description: 'Integer paise' })
  @IsOptional()
  @IsInt()
  @Min(0)
  @Max(MAX_FEE_PAISE)
  readonly feePaise?: number;

  @ApiPropertyOptional({ default: true })
  @IsOptional()
  @IsBoolean()
  readonly isActive?: boolean;

  @ApiPropertyOptional({ type: 'integer', default: 0 })
  @IsOptional()
  @IsInt()
  @Min(0)
  @Max(10_000)
  readonly sortOrder?: number;

  @ApiPropertyOptional({ default: false })
  @IsOptional()
  @IsBoolean()
  readonly bookableByParent?: boolean;

  @ApiPropertyOptional({ default: false })
  @IsOptional()
  @IsBoolean()
  readonly bookableForProspective?: boolean;
}

/** Leave a field out to keep it; null clears description, duration or fee. Code and isClinical stay. */
export class UpdateServiceDto {
  @ApiPropertyOptional({ enum: SERVICE_DIVISIONS, enumName: 'ServiceDivision' })
  @NotNullWhenGiven()
  @IsIn(SERVICE_DIVISIONS)
  readonly division?: ServiceDivision;

  @ApiPropertyOptional({ maxLength: 120 })
  @NotNullWhenGiven()
  @Trim()
  @IsString()
  @Length(2, 120)
  readonly name?: string;

  @ApiPropertyOptional({ type: String, maxLength: 2000, nullable: true })
  @IsOptional()
  @Trim()
  @IsString()
  @Length(1, 2000)
  readonly description?: string | null;

  @ApiPropertyOptional({ type: [String], enum: CONSULTATION_MODES, enumName: 'ConsultationMode' })
  @NotNullWhenGiven()
  @ModeList()
  readonly consultationModes?: ConsultationMode[];

  @ApiPropertyOptional({ type: 'integer', nullable: true, minimum: 5, maximum: 480 })
  @IsOptional()
  @IsInt()
  @Min(5)
  @Max(480)
  readonly defaultDurationMinutes?: number | null;

  @ApiPropertyOptional({ type: 'integer', nullable: true, minimum: 0, description: 'Integer paise' })
  @IsOptional()
  @IsInt()
  @Min(0)
  @Max(MAX_FEE_PAISE)
  readonly feePaise?: number | null;

  @ApiPropertyOptional()
  @NotNullWhenGiven()
  @IsBoolean()
  readonly isActive?: boolean;

  @ApiPropertyOptional({ type: 'integer' })
  @NotNullWhenGiven()
  @IsInt()
  @Min(0)
  @Max(10_000)
  readonly sortOrder?: number;

  @ApiPropertyOptional()
  @NotNullWhenGiven()
  @IsBoolean()
  readonly bookableByParent?: boolean;

  @ApiPropertyOptional()
  @NotNullWhenGiven()
  @IsBoolean()
  readonly bookableForProspective?: boolean;
}

// ─── Clinic settings (settings.manage) ───────────────────────────────────

export class AdminBranchDto {
  @ApiProperty({ format: 'uuid' })
  readonly id!: string;

  @ApiProperty({ type: 'integer', description: 'Send as If-Match to update' })
  readonly version!: number;

  @ApiProperty({ example: 'nizampet' })
  readonly code!: string;

  @ApiProperty({ example: 'CIMHANS Nizampet' })
  readonly name!: string;

  @ApiProperty({ type: String, nullable: true })
  readonly addressLine1!: string | null;

  @ApiProperty({ type: String, nullable: true })
  readonly addressLine2!: string | null;

  @ApiProperty({ type: String, nullable: true })
  readonly city!: string | null;

  @ApiProperty({ type: String, nullable: true })
  readonly state!: string | null;

  @ApiProperty({ type: String, nullable: true, description: 'Empty until CIMHANS confirms it (D15)' })
  readonly postalCode!: string | null;

  @ApiProperty({ example: 'IN' })
  readonly countryCode!: string;

  @ApiProperty({ example: 'Asia/Kolkata' })
  readonly timezone!: string;

  @ApiProperty({ type: String, nullable: true })
  readonly phoneE164!: string | null;

  @ApiProperty({ type: String, nullable: true })
  readonly email!: string | null;

  @ApiProperty()
  readonly isActive!: boolean;

  @ApiProperty({ type: [OpeningHoursDto], description: 'Open days only' })
  readonly hours!: OpeningHoursDto[];
}

export class ClinicSettingsDto {
  @ApiProperty({ type: String, nullable: true })
  readonly name!: string | null;

  @ApiProperty({ type: String, nullable: true })
  readonly website!: string | null;

  @ApiProperty({ type: [String], enum: CONSULTATION_MODES, enumName: 'ConsultationMode' })
  readonly consultationModes!: ConsultationMode[];

  @ApiProperty({ type: [String], enum: LANGUAGES, enumName: 'Language' })
  readonly languages!: Language[];

  @ApiProperty({ description: 'CIMHANS has confirmed the clinic details (D15); not changed here' })
  readonly detailsConfirmed!: boolean;

  @ApiProperty({ description: 'CIMHANS has confirmed the support details (D12); not changed here' })
  readonly supportDetailsConfirmed!: boolean;

  @ApiProperty({ type: [AdminBranchDto] })
  readonly branches!: AdminBranchDto[];
}

export class UpdateClinicSettingsDto {
  @ApiPropertyOptional({ maxLength: 120 })
  @NotNullWhenGiven()
  @Trim()
  @IsString()
  @Length(2, 120)
  readonly name?: string;

  @ApiPropertyOptional({ type: String, nullable: true, example: 'https://example.com/' })
  @IsOptional()
  @Trim()
  @IsUrl({ protocols: ['https'], require_protocol: true })
  @MaxLength(200)
  readonly website?: string | null;

  @ApiPropertyOptional({ type: [String], enum: CONSULTATION_MODES, enumName: 'ConsultationMode' })
  @NotNullWhenGiven()
  @ModeList()
  readonly consultationModes?: ConsultationMode[];

  @ApiPropertyOptional({ type: [String], enum: LANGUAGES, enumName: 'Language' })
  @NotNullWhenGiven()
  @IsArray()
  @ArrayMinSize(1)
  @ArrayUnique()
  @IsIn(LANGUAGES, { each: true })
  readonly languages?: Language[];
}

/** Leave a field out to keep it; null clears an optional field. */
export class UpdateBranchDto {
  @ApiPropertyOptional({ maxLength: 120 })
  @NotNullWhenGiven()
  @Trim()
  @IsString()
  @Length(2, 120)
  readonly name?: string;

  @ApiPropertyOptional({ type: String, maxLength: 200, nullable: true })
  @IsOptional()
  @Trim()
  @IsString()
  @Length(1, 200)
  readonly addressLine1?: string | null;

  @ApiPropertyOptional({ type: String, maxLength: 200, nullable: true })
  @IsOptional()
  @Trim()
  @IsString()
  @Length(1, 200)
  readonly addressLine2?: string | null;

  @ApiPropertyOptional({ type: String, maxLength: 80, nullable: true })
  @IsOptional()
  @Trim()
  @IsString()
  @Length(1, 80)
  readonly city?: string | null;

  @ApiPropertyOptional({ type: String, maxLength: 80, nullable: true })
  @IsOptional()
  @Trim()
  @IsString()
  @Length(1, 80)
  readonly state?: string | null;

  @ApiPropertyOptional({ type: String, nullable: true, example: '500000' })
  @IsOptional()
  @Matches(/^[0-9]{6}$/, { message: 'postalCode must be 6 digits' })
  readonly postalCode?: string | null;

  @ApiPropertyOptional({ type: String, nullable: true, example: '+15555550123' })
  @IsOptional()
  @Matches(E164_PHONE, { message: 'phoneE164 must be a phone number in international form' })
  readonly phoneE164?: string | null;

  @ApiPropertyOptional({ type: String, nullable: true, maxLength: 254 })
  @IsOptional()
  @Trim()
  @IsEmail()
  @MaxLength(254)
  readonly email?: string | null;

  @ApiPropertyOptional()
  @NotNullWhenGiven()
  @IsBoolean()
  readonly isActive?: boolean;
}

export class BranchHoursEntryDto {
  @ApiProperty({ type: 'integer', minimum: 1, maximum: 7, description: 'ISO 8601: 1 = Monday … 7 = Sunday' })
  @IsInt()
  @Min(1)
  @Max(7)
  readonly weekday!: number;

  @ApiProperty({ example: '09:00' })
  @Matches(CLOCK_TIME, { message: 'opensAt must be a time (HH:MM)' })
  readonly opensAt!: string;

  @ApiProperty({ example: '18:00' })
  @Matches(CLOCK_TIME, { message: 'closesAt must be a time (HH:MM)' })
  readonly closesAt!: string;
}

/** The open days of the week; a day left out is closed. */
export class SetBranchHoursDto {
  @ApiProperty({ type: [BranchHoursEntryDto] })
  @IsArray()
  @ArrayMaxSize(7)
  @ValidateNested({ each: true })
  @Type(() => BranchHoursEntryDto)
  readonly hours!: BranchHoursEntryDto[];
}

export class HolidayQueryDto {
  @ApiPropertyOptional({ type: String, format: 'date', description: 'Default: today' })
  @IsOptional()
  @IsCalendarDate()
  readonly from?: string;

  @ApiPropertyOptional({ type: String, format: 'date' })
  @IsOptional()
  @IsCalendarDate()
  readonly to?: string;

  @ApiPropertyOptional({ example: 'nizampet', description: "The branch's holidays and the clinic-wide ones" })
  @IsOptional()
  @Matches(BRANCH_CODE)
  readonly branchCode?: string;
}

export class HolidayDto {
  @ApiProperty({ format: 'uuid' })
  readonly id!: string;

  @ApiProperty({ type: String, format: 'date' })
  readonly date!: string;

  @ApiProperty({ example: 'Sample Holiday' })
  readonly name!: string;

  @ApiProperty({ type: String, nullable: true, description: 'Null: every branch' })
  readonly branchCode!: string | null;
}

export class HolidayListDto {
  @ApiProperty({ type: [HolidayDto] })
  readonly items!: HolidayDto[];
}

export class CreateHolidayDto {
  @ApiProperty({ type: String, format: 'date', description: 'Today or later' })
  @IsCalendarDate()
  readonly date!: string;

  @ApiProperty({ maxLength: 120 })
  @Trim()
  @IsString()
  @Length(2, 120)
  readonly name!: string;

  @ApiPropertyOptional({ example: 'nizampet', description: 'Leave out for every branch' })
  @IsOptional()
  @Matches(BRANCH_CODE)
  readonly branchCode?: string;
}
