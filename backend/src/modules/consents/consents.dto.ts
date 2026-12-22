import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { ArrayMaxSize, ArrayMinSize, ArrayUnique, IsArray, IsIn, IsOptional, IsUUID } from 'class-validator';

export const LANGUAGES = ['en', 'te', 'hi'] as const;
export type Language = (typeof LANGUAGES)[number];

export const CONSENT_KINDS = [
  'terms_of_use',
  'privacy_notice',
  'treatment_consent',
  'telehealth_consent',
  'media_consent',
  'data_sharing_consent',
] as const;
export type ConsentKind = (typeof CONSENT_KINDS)[number];

export class ConsentDocumentSummaryDto {
  @ApiProperty({ format: 'uuid' })
  readonly id!: string;

  @ApiProperty({ enum: CONSENT_KINDS, enumName: 'ConsentKind' })
  readonly kind!: ConsentKind;

  @ApiProperty({ minimum: 1, example: 1 })
  readonly version!: number;

  @ApiProperty({ enum: LANGUAGES, enumName: 'Language' })
  readonly language!: Language;

  @ApiProperty({ example: 'Privacy notice' })
  readonly title!: string;

  @ApiProperty({
    description:
      'Placeholder text that the clinic has not approved (decision D9). Apps show it with a ' +
      '"NOT LEGAL TEXT" notice; production refuses to publish placeholders.',
  })
  readonly isPlaceholder!: boolean;
}

export class ConsentDocumentDto extends ConsentDocumentSummaryDto {
  @ApiProperty({ description: 'Plain text of the document' })
  readonly body!: string;
}

export class ConsentDocumentListDto {
  @ApiProperty({ type: [ConsentDocumentDto] })
  readonly items!: ConsentDocumentDto[];
}

export class ConsentLanguageQueryDto {
  @ApiPropertyOptional({ enum: LANGUAGES, enumName: 'Language', default: 'en' })
  @IsOptional()
  @IsIn(LANGUAGES)
  readonly language?: Language;
}

export class AcceptConsentsDto {
  @ApiProperty({
    type: [String],
    format: 'uuid',
    description: 'Ids of current required documents the user accepts (see GET /me, pendingConsents)',
  })
  @IsArray()
  @ArrayMinSize(1)
  @ArrayMaxSize(10)
  @ArrayUnique()
  @IsUUID('all', { each: true })
  readonly consentDocumentIds!: string[];
}
