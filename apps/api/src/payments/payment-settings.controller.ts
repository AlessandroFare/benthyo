import { Body, Controller, Delete, ForbiddenException, Get, Put } from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { CurrentUser, AccessToken } from '../common/decorators/current-user.decorator';
import { AuthUser } from '../common/types/auth-user.interface';
import { OperatorsService } from '../operators/operators.service';
import { PaymentsService } from './payments.service';

/**
 * A centre's own Stripe account. No platform account, no Connect onboarding:
 * the centre pastes the key it already has and its bookings are charged on its
 * own account. Without one, bookings are simply paid at the centre.
 */
@ApiTags('payments')
@ApiBearerAuth()
@Controller('operators/me/payment-settings')
export class PaymentSettingsController {
  constructor(
    private readonly payments: PaymentsService,
    private readonly operators: OperatorsService,
  ) {}

  @Get()
  @ApiOperation({ summary: 'Is online payment connected for my centre?' })
  async get(@CurrentUser() user: AuthUser, @AccessToken() token: string) {
    const op = await this.operators.getMyOperator(token, user.id);
    return this.payments.getSettings(op.id);
  }

  @Put()
  @ApiOperation({ summary: 'Connect my centre Stripe account (key is tested, then encrypted)' })
  async save(
    @CurrentUser() user: AuthUser,
    @AccessToken() token: string,
    @Body() body: { secret_key: string; publishable_key?: string },
  ) {
    const op = await this.operators.getMyOperator(token, user.id);
    this.assertCanManage(op.role);
    return this.payments.saveSettings(user.id, op.id, body?.secret_key ?? '', body?.publishable_key);
  }

  @Delete()
  @ApiOperation({ summary: 'Disconnect online payment (bookings fall back to pay at the centre)' })
  async remove(@CurrentUser() user: AuthUser, @AccessToken() token: string) {
    const op = await this.operators.getMyOperator(token, user.id);
    this.assertCanManage(op.role);
    return this.payments.removeSettings(op.id);
  }

  /** A Stripe secret key is a credential: staff can see it is connected, but
   *  only an owner or an admin can replace or delete it. */
  private assertCanManage(role: string) {
    if (role !== 'owner' && role !== 'admin') {
      throw new ForbiddenException('Only an owner or admin can change payment settings');
    }
  }
}
