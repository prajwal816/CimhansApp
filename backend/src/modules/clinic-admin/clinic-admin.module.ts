import { Module } from '@nestjs/common';
import {
  AdminBranchesController,
  AdminClinicSettingsController,
  AdminHolidaysController,
  AdminServicesController,
} from './clinic-admin.controllers';
import { ClinicSettingsService } from './clinic-settings.service';
import { ServiceCatalogueService } from './service-catalogue.service';

/** The service catalogue and clinic settings as CIMHANS configures them (M04-D). */
@Module({
  controllers: [
    AdminServicesController,
    AdminClinicSettingsController,
    AdminBranchesController,
    AdminHolidaysController,
  ],
  providers: [ServiceCatalogueService, ClinicSettingsService],
})
export class ClinicAdminModule {}
