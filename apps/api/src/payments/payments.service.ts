import { Injectable, BadRequestException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import Stripe from 'stripe';
import { SupabaseService } from '../database/supabase.service';
import { assertNoError } from '../common/utils/supabase-error.util';
import { CreatePaymentLinkDto } from '../medical/dto/medical.dto';
import { decryptStripeKey, encryptStripeKey } from './operator-stripe';

@Injectable()
export class PaymentsService {
  constructor(
    private readonly supabase: SupabaseService,
    private readonly config: ConfigService,
  ) {}

  /**
   * The centre's own Stripe account, or null when it has not connected one.
   * Every call reads the key fresh: a centre that disconnects stops taking
   * online payments on its next booking, with nothing cached in between.
   */
  async stripeFor(operatorId: string): Promise<Stripe | null> {
    const master = this.config.get<string>('MEDICAL_ENCRYPTION_MASTER_KEY') ?? '';
    const seal = this.config.get<string>('STRIPE_SEAL_KEY') ?? '';
    const row = assertNoError(
      await this.supabase
        .serviceRole()
        .from('operator_payment_settings')
        .select('stripe_secret_key')
        .eq('operator_id', operatorId)
        .maybeSingle(),
    ) as { stripe_secret_key: string } | null;
    if (!row || (!master && !seal)) return null;
    try {
      return new Stripe(decryptStripeKey(row.stripe_secret_key, master, seal || undefined), {
        apiVersion: '2025-02-24.acacia',
      });
    } catch {
      return null;
    }
  }

  /** What Settings may show: never the secret key itself. */
  async getSettings(operatorId: string) {
    const row = assertNoError(
      await this.supabase
        .serviceRole()
        .from('operator_payment_settings')
        .select('stripe_publishable_key, updated_at')
        .eq('operator_id', operatorId)
        .maybeSingle(),
    ) as { stripe_publishable_key: string | null; updated_at: string } | null;
    return row
      ? { connected: true, publishable_key: row.stripe_publishable_key, updated_at: row.updated_at }
      : { connected: false, publishable_key: null, updated_at: null };
  }

  /**
   * Save and prove the key in one call: a key that Stripe rejects is never
   * stored, so Settings cannot say "connected" for an account that will fail
   * at the first booking.
   */
  async saveSettings(
    userId: string,
    operatorId: string,
    secretKey: string,
    publishableKey?: string,
  ) {
    const key = secretKey.trim();
    if (!/^sk_(live|test)_[A-Za-z0-9]+$/.test(key)) {
      throw new BadRequestException('That does not look like a Stripe secret key (sk_live_… or sk_test_…)');
    }
    const stripe = new Stripe(key, { apiVersion: '2025-02-24.acacia' });
    try {
      const account = await stripe.accounts.retrieve();
      if (!account.charges_enabled) {
        throw new BadRequestException(
          'This Stripe account cannot take payments yet — finish its activation first',
        );
      }
    } catch (err) {
      if (err instanceof BadRequestException) throw err;
      throw new BadRequestException('Stripe refused this key — check it and try again');
    }

    const master = this.config.get<string>('MEDICAL_ENCRYPTION_MASTER_KEY') ?? '';
    const seal = this.config.get<string>('STRIPE_SEAL_KEY') ?? '';
    if (!master && !seal) throw new BadRequestException('Server encryption key is not configured');

    assertNoError(
      await this.supabase
        .serviceRole()
        .from('operator_payment_settings')
        .upsert({
          operator_id: operatorId,
          stripe_secret_key: encryptStripeKey(key, master, seal || undefined),
          stripe_publishable_key: publishableKey?.trim() || null,
          updated_by: userId,
          updated_at: new Date().toISOString(),
        }),
    );
    return { connected: true };
  }

  async removeSettings(operatorId: string) {
    assertNoError(
      await this.supabase
        .serviceRole()
        .from('operator_payment_settings')
        .delete()
        .eq('operator_id', operatorId),
    );
    return { connected: false };
  }

  async listForOperator(token: string, operatorId: string) {
    const client = this.supabase.createClient(token);
    return assertNoError(
      await client
        .from('operator_payment_links')
        .select('*')
        .eq('operator_id', operatorId)
        .order('created_at', { ascending: false })
        .limit(50),
    );
  }

  async create(
    token: string,
    userId: string,
    operatorId: string,
    dto: CreatePaymentLinkDto,
  ) {
    const client = this.supabase.createClient(token);
    return assertNoError(
      await client
        .from('operator_payment_links')
        .insert({
          operator_id: operatorId,
          created_by: userId,
          amount_cents: dto.amount_cents,
          currency: dto.currency ?? 'eur',
          description: dto.description,
          payment_url: dto.payment_url,
          customer_email: dto.customer_email ?? null,
        })
        .select('*')
        .single(),
    );
  }
}
