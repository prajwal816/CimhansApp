import { Module } from '@nestjs/common';
import { AdminDashboardService } from './admin-dashboard.service';
import {
  AdminDashboardController,
  ParentDashboardController,
  TherapistDashboardController,
} from './dashboards.controller';
import { ParentDashboardService } from './parent-dashboard.service';
import { TherapistDashboardService } from './therapist-dashboard.service';

/** The first screen of each account type (M03): parent home, therapist "Today", admin overview. */
@Module({
  controllers: [ParentDashboardController, TherapistDashboardController, AdminDashboardController],
  providers: [ParentDashboardService, TherapistDashboardService, AdminDashboardService],
})
export class DashboardsModule {}
