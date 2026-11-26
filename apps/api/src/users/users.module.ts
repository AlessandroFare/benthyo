import { Module } from '@nestjs/common';
import { UsersController } from './users.controller';
import { UsersService } from './users.service';
import { GdprService } from './gdpr.service';
import { AppleRevokeService } from './apple-revoke.service';
import { StorageModule } from '../storage/storage.module';

@Module({
  imports: [StorageModule],
  controllers: [UsersController],
  providers: [UsersService, GdprService, AppleRevokeService],
  exports: [UsersService, GdprService],
})
export class UsersModule {}
