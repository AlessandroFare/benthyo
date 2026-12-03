import { Module } from '@nestjs/common';
import { AdminController } from './admin.controller';
import { AppAdminGuard } from '../common/guards/app-admin.guard';

@Module({
  controllers: [AdminController],
  providers: [AppAdminGuard],
})
export class AdminModule {}
