import { Module } from '@nestjs/common';
import { AdminAuditLogsController } from './audit-logs.controller';
import { AuditLogsService } from './audit-logs.service';

/** The audit log viewer and export (M04-E). */
@Module({
  controllers: [AdminAuditLogsController],
  providers: [AuditLogsService],
})
export class AuditLogsModule {}
