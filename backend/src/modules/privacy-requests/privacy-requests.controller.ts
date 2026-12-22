import { Body, Controller, Get, Post, Query } from '@nestjs/common';
import { ApiBearerAuth, ApiCreatedResponse, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { ConsentNotRequired, RequirePermissions } from '../../core/auth/access.decorators';
import { type AuthenticatedUser } from '../../core/auth/authenticated-user';
import { CurrentUser, RequestOrigin } from '../../core/auth/request.decorators';
import { type AuditOrigin } from '../../core/audit/audit.service';
import { ApiProblemResponses } from '../../core/errors/api-problem-responses';
import { PageQueryDto } from '../../core/http/pagination';
import { CreatePrivacyRequestDto, PrivacyRequestDto, PrivacyRequestPageDto } from './privacy-requests.dto';
import { PrivacyRequestsService } from './privacy-requests.service';

/**
 * The user's own privacy requests. Reachable while consents are pending: someone who does not
 * accept new terms must still be able to ask for deletion or withdraw consent.
 */
@ApiTags('me')
@ApiBearerAuth('firebase')
@RequirePermissions('privacy.submit_own')
@ConsentNotRequired()
@Controller('me/privacy-requests')
export class MePrivacyRequestsController {
  constructor(private readonly privacyRequests: PrivacyRequestsService) {}

  @Post()
  @ApiCreatedResponse({ type: PrivacyRequestDto })
  @ApiProblemResponses(401, 403, 404, 422)
  submit(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Body() body: CreatePrivacyRequestDto,
  ): Promise<PrivacyRequestDto> {
    return this.privacyRequests.submit(user, origin, body);
  }

  @Get()
  @ApiOkResponse({ type: PrivacyRequestPageDto, description: 'Newest first' })
  @ApiProblemResponses(400, 401, 403, 422)
  list(@CurrentUser() user: AuthenticatedUser, @Query() query: PageQueryDto): Promise<PrivacyRequestPageDto> {
    return this.privacyRequests.listOwn(user, query);
  }
}
