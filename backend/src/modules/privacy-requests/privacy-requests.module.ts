import { Module } from '@nestjs/common';
import { MePrivacyRequestsController } from './privacy-requests.controller';
import { PrivacyRequestsService } from './privacy-requests.service';

@Module({
  controllers: [MePrivacyRequestsController],
  providers: [PrivacyRequestsService],
})
export class PrivacyRequestsModule {}
