import { Controller, Get, Query } from '@nestjs/common';
import { ApiBearerAuth, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { AuthenticatedOnly } from '../../core/auth/access.decorators';
import { type AuthenticatedUser } from '../../core/auth/authenticated-user';
import { CurrentUser } from '../../core/auth/request.decorators';
import { ApiProblemResponses } from '../../core/errors/api-problem-responses';
import { PageQueryDto } from '../../core/http/pagination';
import { AnnouncementPageDto } from './announcements.dto';
import { AnnouncementsService } from './announcements.service';

@ApiTags('announcements')
@ApiBearerAuth('firebase')
@AuthenticatedOnly()
@Controller('announcements')
export class AnnouncementsController {
  constructor(private readonly announcements: AnnouncementsService) {}

  @Get()
  @ApiOkResponse({ type: AnnouncementPageDto, description: 'Newest first, for the caller’s audience' })
  @ApiProblemResponses(400, 401, 403, 422)
  list(@CurrentUser() user: AuthenticatedUser, @Query() query: PageQueryDto): Promise<AnnouncementPageDto> {
    return this.announcements.listFor(user, query);
  }
}
