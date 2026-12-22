import { Controller, Get, Inject, Query } from '@nestjs/common';
import { ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { Public } from '../../core/auth/access.decorators';
import { DATABASE, type Database } from '../../core/database/database';
import { ApiProblemResponses } from '../../core/errors/api-problem-responses';
import { ConsentDocumentListDto, ConsentLanguageQueryDto } from './consents.dto';
import { ConsentsService } from './consents.service';

/** The texts people accept, readable before they have an account (registration). */
@ApiTags('consents')
@Public()
@Controller('consent-documents')
export class ConsentDocumentsController {
  constructor(
    @Inject(DATABASE) private readonly db: Database,
    private readonly consents: ConsentsService,
  ) {}

  @Get('current')
  @ApiOkResponse({
    type: ConsentDocumentListDto,
    description: 'The current documents every account must accept, in the language when published in it',
  })
  @ApiProblemResponses(422)
  async current(@Query() query: ConsentLanguageQueryDto): Promise<ConsentDocumentListDto> {
    return { items: await this.consents.currentRequired(this.db, query.language ?? 'en') };
  }
}
