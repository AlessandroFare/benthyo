import { Body, Controller, Get, Param, Post } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { AccessToken, CurrentUser } from '../common/decorators/current-user.decorator';
import { AuthUser } from '../common/types/auth-user.interface';
import { ResolveOperatorClaimDto } from './dto/operator-claim.dto';
import { OperatorClaimsService } from './operator-claims.service';

/**
 * Dive centres claimed by their real owner. Claimants file and read their own
 * claims straight from Supabase (RLS in migration 078); this module is only the
 * moderator side, since the dashboard talks to the API, not the database.
 */
@ApiTags('operator-claims')
@ApiBearerAuth()
@Controller('operator-claims')
export class OperatorClaimsController {
  constructor(private readonly claims: OperatorClaimsService) {}

  @Get('queue')
  @ApiOperation({ summary: 'Open listing claims (moderators)' })
  queue(@CurrentUser() user: AuthUser, @AccessToken() token: string) {
    return this.claims.listOpenForModerator(token, user.id);
  }

  @Post(':id/resolve')
  @ApiOperation({ summary: 'Approve or reject a claim (moderators)' })
  resolve(
    @CurrentUser() user: AuthUser,
    @AccessToken() token: string,
    @Param('id') id: string,
    @Body() dto: ResolveOperatorClaimDto,
  ) {
    return this.claims.resolve(token, user.id, id, dto.action, dto.note);
  }
}
