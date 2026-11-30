import { Module } from '@nestjs/common';
import { OperatorsModule } from '../operators/operators.module';
import { PaymentSettingsController } from './payment-settings.controller';
import { PaymentsController } from './payments.controller';
import { PaymentsService } from './payments.service';
import { StripeService } from './stripe.service';
import { StripeWebhookController } from './stripe-webhook.controller';

@Module({
  imports: [OperatorsModule],
  controllers: [PaymentsController, PaymentSettingsController, StripeWebhookController],
  providers: [PaymentsService, StripeService],
  exports: [StripeService, PaymentsService],
})
export class PaymentsModule {}
