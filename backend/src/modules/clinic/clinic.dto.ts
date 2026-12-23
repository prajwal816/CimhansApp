import { ApiProperty } from '@nestjs/swagger';
import { LANGUAGES, type Language } from '../consents/consents.dto';

export const CONSULTATION_MODES = ['in_person', 'online'] as const;
export type ConsultationMode = (typeof CONSULTATION_MODES)[number];

export const SERVICE_DIVISIONS = [
  'child_development_centre',
  'psychology_memory_clinic',
  'training_internships',
  'research_csr',
] as const;
export type ServiceDivision = (typeof SERVICE_DIVISIONS)[number];

export class OpeningHoursDto {
  @ApiProperty({ type: 'integer', minimum: 1, maximum: 7, description: 'ISO 8601: 1 = Monday … 7 = Sunday' })
  readonly weekday!: number;

  @ApiProperty({ example: '09:00', description: 'Clinic time (the branch time zone)' })
  readonly opensAt!: string;

  @ApiProperty({ example: '18:00' })
  readonly closesAt!: string;
}

export class ClinicBranchDto {
  @ApiProperty({ example: 'nizampet' })
  readonly code!: string;

  @ApiProperty({ example: 'CIMHANS Nizampet' })
  readonly name!: string;

  @ApiProperty({ type: [String], description: 'Street address lines, without city, state and PIN code' })
  readonly addressLines!: string[];

  @ApiProperty({ type: String, nullable: true })
  readonly city!: string | null;

  @ApiProperty({ type: String, nullable: true })
  readonly state!: string | null;

  @ApiProperty({ type: String, nullable: true, description: 'PIN code; empty until the clinic confirms it' })
  readonly postalCode!: string | null;

  @ApiProperty({ example: 'IN' })
  readonly countryCode!: string;

  @ApiProperty({ type: String, nullable: true, description: 'The clinic’s public phone number (E.164)' })
  readonly phoneE164!: string | null;

  @ApiProperty({ type: String, nullable: true, description: 'The clinic’s public email address' })
  readonly email!: string | null;

  @ApiProperty({ example: 'Asia/Kolkata' })
  readonly timezone!: string;

  @ApiProperty({ type: [OpeningHoursDto], description: 'Open days only; a day not listed is closed' })
  readonly hours!: OpeningHoursDto[];
}

export class ClinicServiceDto {
  @ApiProperty({ example: 'speech_language_therapy' })
  readonly code!: string;

  @ApiProperty({ enum: SERVICE_DIVISIONS, enumName: 'ServiceDivision' })
  readonly division!: ServiceDivision;

  @ApiProperty({ example: 'Speech and Language Therapy' })
  readonly name!: string;

  @ApiProperty({ type: String, nullable: true })
  readonly description!: string | null;
}

export class UrgentHelpNumberDto {
  @ApiProperty({ example: 'National emergency number' })
  readonly label!: string;

  @ApiProperty({ example: '112', description: 'As dialled' })
  readonly phone!: string;
}

export class SupportInformationDto {
  @ApiProperty({ type: [UrgentHelpNumberDto], description: 'Setting support.urgent_help' })
  readonly urgentHelp!: UrgentHelpNumberDto[];

  @ApiProperty({
    description: 'Setting messaging.notice; shown on the support screen and in every conversation',
  })
  readonly messagingNotice!: string;

  @ApiProperty({ description: 'CIMHANS has confirmed the urgent-help numbers and the notice (decision D12)' })
  readonly confirmed!: boolean;
}

/** Public clinic information: support screen, contact details, services (PAR-14). */
export class ClinicDto {
  @ApiProperty({ type: String, nullable: true, description: 'Setting clinic.name' })
  readonly name!: string | null;

  @ApiProperty({ type: String, nullable: true, description: 'Setting clinic.website' })
  readonly website!: string | null;

  @ApiProperty({ enum: CONSULTATION_MODES, enumName: 'ConsultationMode', isArray: true })
  readonly consultationModes!: ConsultationMode[];

  @ApiProperty({
    enum: LANGUAGES,
    enumName: 'Language',
    isArray: true,
    description: 'Languages the clinic works in',
  })
  readonly languages!: Language[];

  @ApiProperty({
    description:
      'CIMHANS has confirmed the name, address, phone, email, website and hours (decision D15). ' +
      'Until then apps mark them as not yet confirmed.',
  })
  readonly detailsConfirmed!: boolean;

  @ApiProperty({ type: [ClinicBranchDto] })
  readonly branches!: ClinicBranchDto[];

  @ApiProperty({
    type: [ClinicServiceDto],
    description: 'Active services; durations and fees are not part of it',
  })
  readonly services!: ClinicServiceDto[];

  @ApiProperty({ type: SupportInformationDto })
  readonly support!: SupportInformationDto;
}
