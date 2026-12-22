import { Controller, Get, Inject, ServiceUnavailableException } from '@nestjs/common';
import { ApiOkResponse, ApiProperty, ApiTags } from '@nestjs/swagger';
import { Public } from '../../core/auth/access.decorators';
import { type Database } from '../../core/database/database';
import { DATABASE } from '../../core/database/database.module';
import { ApiProblemResponses } from '../../core/errors/api-problem-responses';

export class HealthStatusDto {
  @ApiProperty({ enum: ['ok'], example: 'ok' })
  readonly status!: 'ok';
}

/** Probes for the hosting platform. They reveal nothing about versions or configuration. */
@ApiTags('health')
@Public()
@Controller('health')
export class HealthController {
  constructor(@Inject(DATABASE) private readonly db: Database) {}

  @Get('live')
  @ApiOkResponse({ type: HealthStatusDto, description: 'The process is running.' })
  live(): HealthStatusDto {
    return { status: 'ok' };
  }

  @Get('ready')
  @ApiOkResponse({ type: HealthStatusDto, description: 'The API can reach its database.' })
  @ApiProblemResponses(503)
  async ready(): Promise<HealthStatusDto> {
    try {
      await this.db.query('select 1');
    } catch {
      throw new ServiceUnavailableException();
    }
    return { status: 'ok' };
  }
}
