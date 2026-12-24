import { Controller, Get, Query, Res } from '@nestjs/common';
import { ApiBearerAuth, ApiOkResponse, ApiProduces, ApiTags } from '@nestjs/swagger';
import { type Response } from 'express';
import { RequirePermissions, RequireRecentSignIn } from '../../core/auth/access.decorators';
import { type AuthenticatedUser } from '../../core/auth/authenticated-user';
import { CurrentUser, RequestOrigin } from '../../core/auth/request.decorators';
import { type AuditOrigin } from '../../core/audit/audit.service';
import { ApiProblemResponses } from '../../core/errors/api-problem-responses';
import { AuditLogFilterDto, AuditLogPageDto, AuditLogQueryDto } from './audit-logs.dto';
import { AuditLogsService } from './audit-logs.service';

/** The audit log viewer (ADM-14). Searches and exports are recorded as audit.search and audit.export. */
@ApiTags('admin')
@ApiBearerAuth('firebase')
@Controller('admin/audit-logs')
export class AdminAuditLogsController {
  constructor(private readonly logs: AuditLogsService) {}

  @Get()
  @RequirePermissions('audit.view')
  @ApiOkResponse({ type: AuditLogPageDto })
  @ApiProblemResponses(400, 401, 403, 422)
  search(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Query() query: AuditLogQueryDto,
  ): Promise<AuditLogPageDto> {
    return this.logs.search(user, origin, query);
  }

  @Get('export')
  @RequirePermissions('audit.view')
  @RequireRecentSignIn()
  @ApiProduces('text/csv')
  @ApiOkResponse({
    description: 'The matching entries as CSV, newest first, without IP addresses (at most 5,000)',
    content: { 'text/csv': { schema: { type: 'string' } } },
  })
  @ApiProblemResponses(401, 403, 422)
  async export(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Query() filter: AuditLogFilterDto,
    @Res({ passthrough: true }) response: Response,
  ): Promise<string> {
    const csv = await this.logs.export(user, origin, filter);
    const stamp = new Date().toISOString().slice(0, 16).replace(/[-:]/g, '').replace('T', '-');
    response.setHeader('Content-Type', 'text/csv; charset=utf-8');
    response.setHeader('Content-Disposition', `attachment; filename="cimhans-audit-${stamp}.csv"`);
    return csv;
  }
}
