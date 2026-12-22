import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import {
  ArrayMaxSize,
  ArrayMinSize,
  ArrayUnique,
  IsArray,
  IsIn,
  IsOptional,
  IsString,
  IsUUID,
  Length,
  Matches,
} from 'class-validator';
import { E164_PHONE, Trim } from '../../core/http/dto-helpers';
import { LANGUAGES, type Language } from '../consents/consents.dto';

/** Invitation tokens: 32 random bytes, base64url without padding. */
export const INVITATION_TOKEN = /^[A-Za-z0-9_-]{43}$/;

class AccountCreationDto {
  @ApiPropertyOptional({ enum: LANGUAGES, enumName: 'Language', default: 'en' })
  @IsOptional()
  @IsIn(LANGUAGES)
  readonly preferredLanguage?: Language;

  @ApiProperty({
    type: [String],
    format: 'uuid',
    description:
      'Ids of every document GET /consent-documents/current lists in preferredLanguage, which the person accepts',
  })
  @IsArray()
  @ArrayMinSize(1)
  @ArrayMaxSize(10)
  @ArrayUnique()
  @IsUUID('all', { each: true })
  readonly acceptedConsentDocumentIds!: string[];
}

/** A parent's account (AUTH-01). Email and password stay with the identity provider. */
export class RegisterParentDto extends AccountCreationDto {
  @ApiProperty({ minLength: 1, maxLength: 120, example: 'Sample Parent' })
  @Trim()
  @IsString()
  @Length(1, 120)
  readonly fullName!: string;

  @ApiProperty({
    example: '+15555550100',
    description: 'Mobile number in E.164 form. It is verified by a one-time code before booking (M05).',
  })
  @IsString()
  @Matches(E164_PHONE, {
    message: 'phoneE164 must be a phone number in E.164 form (+, country code, number)',
  })
  readonly phoneE164!: string;
}

/** A staff member's account from an invitation (AUTH-03); the name comes from the employee profile. */
export class AcceptInvitationDto extends AccountCreationDto {
  @ApiProperty({ description: 'The token from the invitation link', minLength: 43, maxLength: 43 })
  @IsString()
  @Matches(INVITATION_TOKEN, { message: 'token is not a valid invitation token' })
  readonly token!: string;
}
