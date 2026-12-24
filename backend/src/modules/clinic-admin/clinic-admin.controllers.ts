import {
  Body,
  Controller,
  Delete,
  Get,
  Headers,
  HttpCode,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  Put,
  Query,
  Res,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiCreatedResponse,
  ApiNoContentResponse,
  ApiOkResponse,
  ApiTags,
} from '@nestjs/swagger';
import { type Response } from 'express';
import { RequirePermissions } from '../../core/auth/access.decorators';
import { type AuthenticatedUser } from '../../core/auth/authenticated-user';
import { CurrentUser, RequestOrigin } from '../../core/auth/request.decorators';
import { type AuditOrigin } from '../../core/audit/audit.service';
import { ApiProblemResponses } from '../../core/errors/api-problem-responses';
import { ApiIfMatch, expectedVersion, withEntityTag } from '../../core/http/if-match';
import {
  AdminBranchDto,
  AdminServiceDto,
  AdminServiceListDto,
  AdminServiceQueryDto,
  ClinicSettingsDto,
  CreateHolidayDto,
  CreateServiceDto,
  HolidayDto,
  HolidayListDto,
  HolidayQueryDto,
  SetBranchHoursDto,
  UpdateBranchDto,
  UpdateClinicSettingsDto,
  UpdateServiceDto,
} from './clinic-admin.dto';
import { ClinicSettingsService } from './clinic-settings.service';
import { ServiceCatalogueService } from './service-catalogue.service';

const uuid = () => new ParseUUIDPipe();

/** The service catalogue (ADM-07): durations, fees in paise, modes and booking flags (D5). */
@ApiTags('admin')
@ApiBearerAuth('firebase')
@Controller('admin/services')
export class AdminServicesController {
  constructor(private readonly services: ServiceCatalogueService) {}

  @Get()
  @RequirePermissions('services.manage')
  @ApiOkResponse({ type: AdminServiceListDto })
  @ApiProblemResponses(401, 403, 422)
  list(@Query() query: AdminServiceQueryDto): Promise<AdminServiceListDto> {
    return this.services.list(query);
  }

  @Post()
  @RequirePermissions('services.manage')
  @ApiCreatedResponse({ type: AdminServiceDto })
  @ApiProblemResponses(401, 403, 409, 422)
  async create(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Body() body: CreateServiceDto,
    @Res({ passthrough: true }) response: Response,
  ): Promise<AdminServiceDto> {
    return withEntityTag(response, await this.services.create(user, origin, body));
  }

  @Get(':id')
  @RequirePermissions('services.manage')
  @ApiOkResponse({ type: AdminServiceDto })
  @ApiProblemResponses(400, 401, 403, 404)
  async get(
    @Param('id', uuid()) id: string,
    @Res({ passthrough: true }) response: Response,
  ): Promise<AdminServiceDto> {
    return withEntityTag(response, await this.services.get(id));
  }

  @Patch(':id')
  @RequirePermissions('services.manage')
  @ApiIfMatch()
  @ApiOkResponse({ type: AdminServiceDto })
  @ApiProblemResponses(400, 401, 403, 404, 409, 422)
  async update(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('id', uuid()) id: string,
    @Headers('if-match') ifMatch: string | undefined,
    @Body() body: UpdateServiceDto,
    @Res({ passthrough: true }) response: Response,
  ): Promise<AdminServiceDto> {
    const version = expectedVersion(ifMatch);
    return withEntityTag(response, await this.services.update(user, origin, id, version, body));
  }
}

/** Clinic details, consultation modes and languages (ADM-15). Confirmation stays CIMHANS's (D15). */
@ApiTags('admin')
@ApiBearerAuth('firebase')
@Controller('admin/clinic-settings')
export class AdminClinicSettingsController {
  constructor(private readonly settings: ClinicSettingsService) {}

  @Get()
  @RequirePermissions('settings.manage')
  @ApiOkResponse({ type: ClinicSettingsDto })
  @ApiProblemResponses(401, 403)
  get(): Promise<ClinicSettingsDto> {
    return this.settings.get();
  }

  @Patch()
  @RequirePermissions('settings.manage')
  @ApiOkResponse({ type: ClinicSettingsDto })
  @ApiProblemResponses(401, 403, 422)
  update(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Body() body: UpdateClinicSettingsDto,
  ): Promise<ClinicSettingsDto> {
    return this.settings.update(user, origin, body);
  }
}

/** Branch details and opening hours (ADM-15). Hours are the clinic's, never therapist availability. */
@ApiTags('admin')
@ApiBearerAuth('firebase')
@Controller('admin/branches')
export class AdminBranchesController {
  constructor(private readonly settings: ClinicSettingsService) {}

  @Patch(':id')
  @RequirePermissions('settings.manage')
  @ApiIfMatch()
  @ApiOkResponse({ type: AdminBranchDto })
  @ApiProblemResponses(400, 401, 403, 404, 409, 422)
  async update(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('id', uuid()) id: string,
    @Headers('if-match') ifMatch: string | undefined,
    @Body() body: UpdateBranchDto,
    @Res({ passthrough: true }) response: Response,
  ): Promise<AdminBranchDto> {
    const version = expectedVersion(ifMatch);
    return withEntityTag(response, await this.settings.updateBranch(user, origin, id, version, body));
  }

  @Put(':id/hours')
  @RequirePermissions('settings.manage')
  @ApiOkResponse({ type: AdminBranchDto })
  @ApiProblemResponses(400, 401, 403, 404, 422)
  async setHours(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('id', uuid()) id: string,
    @Body() body: SetBranchHoursDto,
    @Res({ passthrough: true }) response: Response,
  ): Promise<AdminBranchDto> {
    return withEntityTag(response, await this.settings.setHours(user, origin, id, body));
  }
}

/** Clinic holidays (ADM-15): for one branch or every branch. Booking around them is M05. */
@ApiTags('admin')
@ApiBearerAuth('firebase')
@Controller('admin/holidays')
export class AdminHolidaysController {
  constructor(private readonly settings: ClinicSettingsService) {}

  @Get()
  @RequirePermissions('settings.manage')
  @ApiOkResponse({ type: HolidayListDto })
  @ApiProblemResponses(401, 403, 422)
  list(@Query() query: HolidayQueryDto): Promise<HolidayListDto> {
    return this.settings.holidays(query);
  }

  @Post()
  @RequirePermissions('settings.manage')
  @ApiCreatedResponse({ type: HolidayDto })
  @ApiProblemResponses(401, 403, 409, 422)
  create(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Body() body: CreateHolidayDto,
  ): Promise<HolidayDto> {
    return this.settings.addHoliday(user, origin, body);
  }

  @Delete(':id')
  @HttpCode(204)
  @RequirePermissions('settings.manage')
  @ApiNoContentResponse({ description: 'The holiday is removed' })
  @ApiProblemResponses(400, 401, 403, 404, 409)
  async remove(
    @CurrentUser() user: AuthenticatedUser,
    @RequestOrigin() origin: AuditOrigin,
    @Param('id', uuid()) id: string,
  ): Promise<void> {
    await this.settings.removeHoliday(user, origin, id);
  }
}
