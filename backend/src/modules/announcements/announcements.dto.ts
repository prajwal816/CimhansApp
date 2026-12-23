import { ApiProperty } from '@nestjs/swagger';

/** A published clinic notice. Announcements never contain patient information. */
export class AnnouncementDto {
  @ApiProperty({ format: 'uuid' })
  readonly id!: string;

  @ApiProperty({ example: 'Sample announcement' })
  readonly title!: string;

  @ApiProperty({ description: 'Plain text' })
  readonly body!: string;

  @ApiProperty({ type: String, format: 'date-time' })
  readonly publishedAt!: Date;

  @ApiProperty({ type: String, format: 'date-time', nullable: true })
  readonly expiresAt!: Date | null;
}

export class AnnouncementPageDto {
  @ApiProperty({ type: [AnnouncementDto] })
  readonly items!: AnnouncementDto[];

  @ApiProperty({ type: String, nullable: true })
  readonly nextCursor!: string | null;
}
