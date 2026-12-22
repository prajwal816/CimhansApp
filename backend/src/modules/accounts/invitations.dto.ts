import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { IsEmail, IsIn, IsOptional, IsString, IsUUID, Matches, MaxLength } from 'class-validator';
import { PageQueryDto } from '../../core/http/pagination';
import { Trim } from '../../core/http/dto-helpers';

export const INVITATION_STATUSES = ['open', 'accepted', 'revoked', 'expired'] as const;
export type InvitationStatus = (typeof INVITATION_STATUSES)[number];

export const STAFF_ACCOUNT_TYPES = ['therapist', 'admin'] as const;
export type StaffAccountType = (typeof STAFF_ACCOUNT_TYPES)[number];

/** Role keys as the database checks them (roles.key). */
export const ROLE_KEY = /^[a-z][a-z_]{2,40}$/;

export class CreateInvitationDto {
  @ApiProperty({ format: 'uuid', description: 'The employee profile the account will belong to' })
  @IsUUID('all')
  readonly employeeProfileId!: string;

  @ApiProperty({ maxLength: 254, example: 'sample.therapist@example.com' })
  @Trim()
  @IsEmail()
  @MaxLength(254)
  readonly email!: string;

  @ApiProperty({
    example: 'therapist',
    description:
      'Initial role; it decides the account type. Clinical supervisor and director roles are granted ' +
      'by the clinical director after acceptance, never by invitation.',
  })
  @IsString()
  @Matches(ROLE_KEY, { message: 'roleKey is not a valid role key' })
  readonly roleKey!: string;
}

export class InvitationDto {
  @ApiProperty({ format: 'uuid' })
  readonly id!: string;

  @ApiProperty({ example: 'sample.therapist@example.com' })
  readonly email!: string;

  @ApiProperty({ enum: STAFF_ACCOUNT_TYPES, enumName: 'StaffAccountType' })
  readonly accountType!: StaffAccountType;

  @ApiProperty({ example: 'therapist' })
  readonly roleKey!: string;

  @ApiProperty({ format: 'uuid' })
  readonly employeeProfileId!: string;

  @ApiProperty({ example: 'Sample Therapist' })
  readonly employeeName!: string;

  @ApiProperty({ enum: INVITATION_STATUSES, enumName: 'InvitationStatus' })
  readonly status!: InvitationStatus;

  @ApiProperty({ type: String, format: 'date-time' })
  readonly expiresAt!: Date;

  @ApiProperty({ format: 'uuid', description: 'The admin who sent the invitation' })
  readonly invitedBy!: string;

  @ApiProperty({ type: String, format: 'date-time' })
  readonly createdAt!: Date;

  @ApiProperty({ type: String, format: 'date-time', nullable: true })
  readonly acceptedAt!: Date | null;

  @ApiProperty({ type: String, format: 'date-time', nullable: true })
  readonly revokedAt!: Date | null;
}

export class CreatedInvitationDto {
  @ApiProperty({ type: InvitationDto })
  readonly invitation!: InvitationDto;

  @ApiProperty({
    description:
      'The single-use invitation token, shown only in this response; the database keeps only its hash. ' +
      'Until invitation emails are sent (M07), give it to the employee in the invitation link.',
  })
  readonly token!: string;
}

export class InvitationListQueryDto extends PageQueryDto {
  @ApiPropertyOptional({ enum: INVITATION_STATUSES, enumName: 'InvitationStatus' })
  @IsOptional()
  @IsIn(INVITATION_STATUSES)
  readonly status?: InvitationStatus;
}

export class InvitationPageDto {
  @ApiProperty({ type: [InvitationDto] })
  readonly items!: InvitationDto[];

  @ApiProperty({ type: String, nullable: true })
  readonly nextCursor!: string | null;
}
