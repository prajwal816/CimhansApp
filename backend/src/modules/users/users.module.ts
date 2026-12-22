import { Module } from '@nestjs/common';
import { ConsentsModule } from '../consents/consents.module';
import { MeController } from './me.controller';
import { UsersService } from './users.service';

@Module({
  imports: [ConsentsModule],
  controllers: [MeController],
  providers: [UsersService],
  exports: [UsersService],
})
export class UsersModule {}
