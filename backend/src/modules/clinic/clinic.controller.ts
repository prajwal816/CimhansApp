import { Controller, Get } from '@nestjs/common';
import { ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { Public } from '../../core/auth/access.decorators';
import { ApiProblemResponses } from '../../core/errors/api-problem-responses';
import { ClinicDto } from './clinic.dto';
import { ClinicService } from './clinic.service';

/** Clinic information anyone may read: the support screen works before sign-in too (PAR-14). */
@ApiTags('clinic')
@Public()
@Controller('clinic')
export class ClinicController {
  constructor(private readonly clinic: ClinicService) {}

  @Get()
  @ApiOkResponse({ type: ClinicDto })
  @ApiProblemResponses(503)
  information(): Promise<ClinicDto> {
    return this.clinic.information();
  }
}
