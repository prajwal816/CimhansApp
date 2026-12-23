import { Controller, Get, Query } from '@nestjs/common';
import { ApiBearerAuth, ApiOkResponse, ApiTags } from '@nestjs/swagger';
import { AuthenticatedOnly, RequirePermissions } from '../../core/auth/access.decorators';
import { type AuthenticatedUser } from '../../core/auth/authenticated-user';
import { CurrentUser, RequestOrigin } from '../../core/auth/request.decorators';
import { type AuditOrigin } from '../../core/audit/audit.service';
import { ApiProblemResponses } from '../../core/errors/api-problem-responses';
import { AdminDashboardDto } from './admin-dashboard.dto';
import { AdminDashboardService } from './admin-dashboard.service';
import { ParentDashboardDto, ParentDashboardQueryDto } from './parent-dashboard.dto';
import { ParentDashboardService } from './parent-dashboard.service';
import { TherapistDashboardDto } from './therapist-dashboard.dto';
import { TherapistDashboardService } from './therapist-dashboard.service';

@ApiTags('dashboards')
@ApiBearerAuth('firebase')
@RequirePermissions('children.view_own')
@Controller('parent/dashboard')
export class ParentDashboardController {
  constructor(private readonly dashboards: ParentDashboardService) {}

  @Get()
  @ApiOkResponse({ type: ParentDashboardDto })
  @ApiProblemResponses(401, 403, 404, 422)
  get(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Query() query: ParentDashboardQueryDto,
  ): Promise<ParentDashboardDto> {
    return this.dashboards.dashboard(user, origin, query.patientId);
  }
}

@ApiTags('dashboards')
@ApiBearerAuth('firebase')
@RequirePermissions('patients.view_assigned')
@Controller('therapist/dashboard')
export class TherapistDashboardController {
  constructor(private readonly dashboards: TherapistDashboardService) {}

  @Get()
  @ApiOkResponse({ type: TherapistDashboardDto })
  @ApiProblemResponses(401, 403)
  get(@CurrentUser() user: AuthenticatedUser): Promise<TherapistDashboardDto> {
    return this.dashboards.dashboard(user);
  }
}

/**
 * Any admin account; the service checks the account type (403 for others) and shows each section
 * by its own permission, since no single permission is held by every admin role.
 */
@ApiTags('dashboards')
@ApiBearerAuth('firebase')
@AuthenticatedOnly()
@Controller('admin/dashboard')
export class AdminDashboardController {
  constructor(private readonly dashboards: AdminDashboardService) {}

  @Get()
  @ApiOkResponse({ type: AdminDashboardDto })
  @ApiProblemResponses(401, 403)
  get(@CurrentUser() user: AuthenticatedUser): Promise<AdminDashboardDto> {
    return this.dashboards.dashboard(user);
  }
}
