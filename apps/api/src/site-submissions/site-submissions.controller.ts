import { Body, Controller, Get, Param, Post } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { AccessToken, CurrentUser } from '../common/decorators/current-user.decorator';
import { AuthUser } from '../common/types/auth-user.interface';
import { ResolveSiteSubmissionDto } from './dto/site-submission.dto';
import { SiteSubmissionsService } from './site-submissions.service';

/**
 * Diver-proposed dive sites. Divers file and read their own submissions
 * straight from Supabase (RLS in migration 076); this module is only the
 * moderator side, since the dashboard talks to the API, not the database.
 */
@ApiTags('site-submissions')
@ApiBearerAuth()
@Controller('site-submissions')
export class SiteSubmissionsController {
  constructor(private readonly submissions: SiteSubmissionsService) {}

  @Get('queue')
  @ApiOperation({ summary: 'Open dive-site submissions (moderators)' })
  queue(@CurrentUser() user: AuthUser, @AccessToken() token: string) {
    return this.submissions.listOpenForModerator(token, user.id);
  }

  @Post(':id/resolve')
  @ApiOperation({ summary: 'Approve or reject a submission (moderators)' })
  resolve(
    @CurrentUser() user: AuthUser,
    @AccessToken() token: string,
    @Param('id') id: string,
    @Body() dto: ResolveSiteSubmissionDto,
  ) {
    return this.submissions.resolve(token, user.id, id, dto.action, dto.note);
  }
}
