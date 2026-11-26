import { Module } from '@nestjs/common';
import { SiteSubmissionsController } from './site-submissions.controller';
import { SiteSubmissionsService } from './site-submissions.service';

@Module({
  controllers: [SiteSubmissionsController],
  providers: [SiteSubmissionsService],
})
export class SiteSubmissionsModule {}
