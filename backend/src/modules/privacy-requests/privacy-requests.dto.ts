import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { IsIn, IsOptional, IsString, IsUUID, MaxLength } from 'class-validator';
import { Trim } from '../../core/http/dto-helpers';

/** Kinds of privacy request (privacy_requests.kind). The app offers those of AUTH-13. */
export const PRIVACY_REQUEST_KINDS = [
  'access',
  'correction',
  'erasure',
  'account_deletion',
  'consent_withdrawal',
  'grievance',
  'nomination',
] as const;
export type PrivacyRequestKind = (typeof PRIVACY_REQUEST_KINDS)[number];

export const PRIVACY_REQUEST_STATUSES = [
  'submitted',
  'in_review',
  'completed',
  'rejected',
  'withdrawn',
] as const;
export type PrivacyRequestStatus = (typeof PRIVACY_REQUEST_STATUSES)[number];

export class CreatePrivacyRequestDto {
  @ApiProperty({ enum: PRIVACY_REQUEST_KINDS, enumName: 'PrivacyRequestKind' })
  @IsIn(PRIVACY_REQUEST_KINDS)
  readonly kind!: PrivacyRequestKind;

  @ApiPropertyOptional({ maxLength: 4000, description: 'What the request is about, in the person’s words' })
  @IsOptional()
  @Trim()
  @IsString()
  @MaxLength(4000)
  readonly details?: string;

  @ApiPropertyOptional({
    format: 'uuid',
    description: 'A child the request is about; only for their verified guardian (else 404)',
  })
  @IsOptional()
  @IsUUID('all')
  readonly patientId?: string;
}

/** The requester's view: the clinic's due date and handler stay internal. */
export class PrivacyRequestDto {
  @ApiProperty({ format: 'uuid' })
  readonly id!: string;

  @ApiProperty({ enum: PRIVACY_REQUEST_KINDS, enumName: 'PrivacyRequestKind' })
  readonly kind!: PrivacyRequestKind;

  @ApiProperty({ enum: PRIVACY_REQUEST_STATUSES, enumName: 'PrivacyRequestStatus' })
  readonly status!: PrivacyRequestStatus;

  @ApiProperty({ type: String, nullable: true })
  readonly details!: string | null;

  @ApiProperty({ type: String, format: 'uuid', nullable: true })
  readonly patientId!: string | null;

  @ApiProperty({ type: String, format: 'date-time' })
  readonly createdAt!: Date;

  @ApiProperty({ type: String, format: 'date-time', nullable: true })
  readonly closedAt!: Date | null;
}

export class PrivacyRequestPageDto {
  @ApiProperty({ type: [PrivacyRequestDto] })
  readonly items!: PrivacyRequestDto[];

  @ApiProperty({ type: String, nullable: true })
  readonly nextCursor!: string | null;
}
