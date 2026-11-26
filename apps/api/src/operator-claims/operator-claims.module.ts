import { Module } from '@nestjs/common';
import { OperatorClaimsController } from './operator-claims.controller';
import { OperatorClaimsService } from './operator-claims.service';

@Module({
  controllers: [OperatorClaimsController],
  providers: [OperatorClaimsService],
})
export class OperatorClaimsModule {}
