import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { IsIn, IsOptional, IsString, Length } from 'class-validator';
import { ACCOUNT_TYPES, type AccountType } from '../../core/auth/authenticated-user';
import { PERMISSIONS, type PermissionKey } from '../../core/auth/permissions';
import { Trim } from '../../core/http/dto-helpers';
import { ConsentDocumentSummaryDto, LANGUAGES, type Language } from '../consents/consents.dto';

/** The signed-in user's own account. The app opens the shell for accountType (AUTH-06). */
export class MeDto {
  @ApiProperty({ format: 'uuid' })
  readonly id!: string;

  @ApiProperty({ enum: ACCOUNT_TYPES, enumName: 'AccountType', description: 'Never changes' })
  readonly accountType!: AccountType;

  @ApiProperty({ example: 'Sample Parent' })
  readonly fullName!: string;

  @ApiProperty({ example: 'sample.parent@example.com' })
  readonly email!: string;

  @ApiProperty()
  readonly emailVerified!: boolean;

  @ApiProperty({ type: String, nullable: true, example: '+15555550100' })
  readonly phoneE164!: string | null;

  @ApiProperty()
  readonly phoneVerified!: boolean;

  @ApiProperty({ enum: LANGUAGES, enumName: 'Language' })
  readonly preferredLanguage!: Language;

  @ApiProperty({ type: [String], example: ['parent'], description: 'Role keys, for display only' })
  readonly roles!: string[];

  @ApiProperty({
    type: [String],
    enum: PERMISSIONS,
    enumName: 'PermissionKey',
    description: 'What the server allows; the app hides what it would refuse',
  })
  readonly permissions!: PermissionKey[];

  @ApiProperty({ description: 'Staff accounts need a second factor (AUTH-04)' })
  readonly mfaRequired!: boolean;

  @ApiProperty({ description: 'This sign-in used a second factor' })
  readonly mfaSatisfied!: boolean;

  @ApiProperty({
    type: 'integer',
    nullable: true,
    minimum: 5,
    maximum: 240,
    description:
      'Staff: minutes without activity after which the web app ends the session (AUTH-11, setting ' +
      'security.staff_idle_lock_minutes). Parents: null',
  })
  readonly idleLockMinutes!: number | null;

  @ApiProperty({
    type: [ConsentDocumentSummaryDto],
    description: 'Documents to review and accept before anything but /me… can be used',
  })
  readonly pendingConsents!: ConsentDocumentSummaryDto[];
}

export class UpdateMeDto {
  @ApiPropertyOptional({ minLength: 1, maxLength: 120, example: 'Sample Parent' })
  @IsOptional()
  @Trim()
  @IsString()
  @Length(1, 120)
  readonly fullName?: string;

  @ApiPropertyOptional({ enum: LANGUAGES, enumName: 'Language' })
  @IsOptional()
  @IsIn(LANGUAGES)
  readonly preferredLanguage?: Language;
}
