import { Module } from '@nestjs/common';
import { ConsentDocumentsController } from './consent-documents.controller';
import { ConsentsService } from './consents.service';

@Module({
  controllers: [ConsentDocumentsController],
  providers: [ConsentsService],
  exports: [ConsentsService],
})
export class ConsentsModule {}
