import { type DynamicModule, Module } from '@nestjs/common';
import { APP_FILTER, APP_GUARD, APP_PIPE } from '@nestjs/core';
import { AuditModule } from './core/audit/audit.module';
import { AccessGuard } from './core/auth/access.guard';
import { AuthModule } from './core/auth/auth.module';
import { ConfigModule } from './core/config/config.module';
import { type AppConfig } from './core/config/env';
import { DatabaseModule } from './core/database/database.module';
import { ProblemDetailsFilter } from './core/errors/problem-details.filter';
import { createValidationPipe } from './core/errors/validation';
import { ClientRateLimitGuard, RateLimitModule, UserRateLimitGuard } from './core/http/rate-limit';
import { AccountsModule } from './modules/accounts/accounts.module';
import { AnnouncementsModule } from './modules/announcements/announcements.module';
import { AuditLogsModule } from './modules/audit-logs/audit-logs.module';
import { ClinicModule } from './modules/clinic/clinic.module';
import { ClinicAdminModule } from './modules/clinic-admin/clinic-admin.module';
import { ConsentsModule } from './modules/consents/consents.module';
import { DashboardsModule } from './modules/dashboards/dashboards.module';
import { EmployeesModule } from './modules/employees/employees.module';
import { FamiliesModule } from './modules/families/families.module';
import { AllocationModule } from './modules/allocation/allocation.module';
import { HealthModule } from './modules/health/health.module';
import { PermissionsModule } from './modules/permissions/permissions.module';
import { PrivacyRequestsModule } from './modules/privacy-requests/privacy-requests.module';
import { UsersModule } from './modules/users/users.module';

/**
 * Root module. Feature modules (patients, appointments, tasks, …) are added milestone by
 * milestone; see docs/08-milestones.md.
 */
@Module({})
export class AppModule {
  static forRoot(config: AppConfig): DynamicModule {
    return {
      module: AppModule,
      imports: [
        ConfigModule.forRoot(config),
        DatabaseModule.forRoot(),
        AuditModule,
        AuthModule,
        RateLimitModule,
        HealthModule,
        ConsentsModule,
        UsersModule,
        AccountsModule,
        PermissionsModule,
        PrivacyRequestsModule,
        ClinicModule,
        AnnouncementsModule,
        DashboardsModule,
        EmployeesModule,
        FamiliesModule,
        AllocationModule,
        ClinicAdminModule,
        AuditLogsModule,
      ],
      providers: [
        // Global guards run in this order: client rate limit, access, user rate limit.
        { provide: APP_GUARD, useClass: ClientRateLimitGuard },
        { provide: APP_GUARD, useClass: AccessGuard },
        { provide: APP_GUARD, useClass: UserRateLimitGuard },
        { provide: APP_FILTER, useClass: ProblemDetailsFilter },
        { provide: APP_PIPE, useFactory: createValidationPipe },
      ],
    };
  }
}
