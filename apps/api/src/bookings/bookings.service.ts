import {
  Injectable,
  Logger,
  BadRequestException,
  NotFoundException,
  ServiceUnavailableException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import type { SupabaseClient } from '@supabase/supabase-js';
import { SupabaseService } from '../database/supabase.service';
import { assertNoError } from '../common/utils/supabase-error.util';
import { PaymentsService } from '../payments/payments.service';
import type { CreateBookingSlotDto, UpdateBookingSlotDto, CreateBookingDto, SlotQueryDto } from './dto/bookings.dto';

@Injectable()
export class BookingsService {
  private readonly logger = new Logger(BookingsService.name);

  constructor(
    private readonly supabase: SupabaseService,
    private readonly configService: ConfigService,
    private readonly payments: PaymentsService,
  ) {}

  // ─── Booking Slots (operator-facing) ───────────────────────────────────

  async listSlots(token: string, operatorId: string, query: SlotQueryDto) {
    const client = this.supabase.createClient(token);
    let q = client
      .from('booking_slots')
      .select(
        '*, dive_site:dive_sites(id, name, slug, location), ' +
          'boat:operator_boats(id, name)',
      )
      .eq('operator_id', operatorId);

    if (query.from_date) q = q.gte('trip_date', query.from_date);
    if (query.to_date) q = q.lte('trip_date', query.to_date);

    const slots = assertNoError(
      await q
        .order('trip_date', { ascending: true })
        .limit(query.limit ?? 200),
    );
    const rows = (slots ?? []) as unknown as Array<Record<string, unknown>>;
    if (rows.length === 0) return rows;

    const ids = rows.map((s) => s['id'] as string);
    const waitlist = assertNoError(
      await client
        .from('booking_waitlist')
        .select('slot_id')
        .in('slot_id', ids),
    ) as Array<{ slot_id: string }> | null;

    const counts = new Map<string, number>();
    for (const row of waitlist ?? []) {
      counts.set(row.slot_id, (counts.get(row.slot_id) ?? 0) + 1);
    }
    return rows.map((s) => ({ ...s, waitlist_count: counts.get(s['id'] as string) ?? 0 }));
  }

  async createSlot(token: string, userId: string, operatorId: string, dto: CreateBookingSlotDto) {
    if (!dto.dive_site_id && !dto.site_label) {
      throw new BadRequestException('Give a dive_site_id or a site_label');
    }
    if (dto.trip_date < new Date().toISOString().slice(0, 10)) {
      throw new BadRequestException('The departure date is in the past');
    }
    const client = this.supabase.createClient(token);
    return assertNoError(
      await client
        .from('booking_slots')
        .insert({
          operator_id: operatorId,
          dive_site_id: dto.dive_site_id ?? null,
          site_label: dto.site_label ?? null,
          trip_date: dto.trip_date,
          depart_at: dto.depart_at ?? null,
          boat_id: dto.boat_id ?? null,
          guide_id: dto.guide_id ?? null,
          price_cents: dto.price_cents,
          currency: dto.currency ?? 'eur',
          max_capacity: dto.max_capacity,
          description: dto.description ?? null,
          meeting_point: dto.meeting_point ?? null,
          meeting_time: dto.meeting_time ?? null,
          return_time: dto.return_time ?? null,
          checklist: dto.checklist ?? [],
          created_by: userId,
        })
        .select('*')
        .single(),
    );
  }

  async updateSlot(token: string, operatorId: string, slotId: string, dto: UpdateBookingSlotDto) {
    const client = this.supabase.createClient(token);
    return assertNoError(
      await client
        .from('booking_slots')
        .update({
          ...dto,
          updated_at: new Date().toISOString(),
        })
        .eq('id', slotId)
        .eq('operator_id', operatorId)
        .select('*')
        .single(),
    );
  }

  async deleteSlot(token: string, operatorId: string, slotId: string) {
    const client = this.supabase.createClient(token);
    return assertNoError(
      await client
        .from('booking_slots')
        .delete()
        .eq('id', slotId)
        .eq('operator_id', operatorId),
    );
  }

  async duplicateSlot(token: string, slotId: string, tripDate?: string) {
    const client = this.supabase.createClient(token);
    const { data, error } = await client.rpc('duplicate_booking_slot', {
      p_slot_id: slotId,
      p_trip_date: tripDate ?? null,
    });
    if (error) throw new BadRequestException(error.message);
    const result = data as { error?: string };
    if (result?.error) throw new BadRequestException(result.error);
    return result;
  }

  async listWaitlist(token: string, operatorId: string, slotId: string) {
    const client = this.supabase.createClient(token);
    const slot = assertNoError(
      await client
        .from('booking_slots')
        .select('id')
        .eq('id', slotId)
        .eq('operator_id', operatorId)
        .maybeSingle(),
    );
    if (!slot) throw new NotFoundException('Slot not found');

    return assertNoError(
      await client
        .from('booking_waitlist')
        .select(
          'id, created_at, user:users(id, username, full_name, certification_level, total_dives)',
        )
        .eq('slot_id', slotId)
        .order('created_at', { ascending: true }),
    );
  }

  async getSlotReadiness(token: string, operatorId: string, slotId: string) {
    const client = this.supabase.createClient(token);
    const slot = assertNoError(
      await client
        .from('booking_slots')
        .select('id')
        .eq('id', slotId)
        .eq('operator_id', operatorId)
        .maybeSingle(),
    );
    if (!slot) throw new NotFoundException('Slot not found');
    const { data, error } = await client.rpc('slot_readiness', { p_slot_id: slotId });
    if (error) throw new BadRequestException(error.message);
    return data ?? [];
  }

  /** Confirm the booking belongs to this centre before the RPC sees it. */
  private async assertSlotOfOperator(
    client: SupabaseClient,
    operatorId: string,
    slotId: string,
  ) {
    const slot = assertNoError(
      await client
        .from('booking_slots')
        .select('id')
        .eq('id', slotId)
        .eq('operator_id', operatorId)
        .maybeSingle(),
    );
    if (!slot) throw new NotFoundException('Slot not found');
  }

  async markNoShow(token: string, operatorId: string, bookingId: string) {
    const client = this.supabase.createClient(token);
    const booking = assertNoError(
      await client
        .from('bookings')
        .select('id')
        .eq('id', bookingId)
        .eq('operator_id', operatorId)
        .maybeSingle(),
    );
    if (!booking) throw new NotFoundException('Booking not found');
    const { data, error } = await client.rpc('mark_no_show', { p_booking_id: bookingId });
    if (error) throw new BadRequestException(error.message);
    return data;
  }

  async clearNoShow(token: string, operatorId: string, bookingId: string) {
    const client = this.supabase.createClient(token);
    const booking = assertNoError(
      await client
        .from('bookings')
        .select('id')
        .eq('id', bookingId)
        .eq('operator_id', operatorId)
        .maybeSingle(),
    );
    if (!booking) throw new NotFoundException('Booking not found');
    const { data, error } = await client.rpc('clear_no_show', { p_booking_id: bookingId });
    if (error) throw new BadRequestException(error.message);
    return data;
  }

  async remindSlot(token: string, operatorId: string, slotId: string) {
    const client = this.supabase.createClient(token);
    await this.assertSlotOfOperator(client, operatorId, slotId);
    const { data, error } = await client.rpc('remind_slot', { p_slot_id: slotId });
    if (error) throw new BadRequestException(error.message);
    return data;
  }

  async warnWeather(token: string, operatorId: string, slotId: string, message?: string) {
    const client = this.supabase.createClient(token);
    await this.assertSlotOfOperator(client, operatorId, slotId);
    const { data, error } = await client.rpc('notify_slot_weather', {
      p_slot_id: slotId,
      p_message: message ?? null,
    });
    if (error) throw new BadRequestException(error.message);
    return data;
  }

  async joinWaitlist(token: string, userId: string, slotId: string) {
    const client = this.supabase.createClient(token);
    const { data, error } = await client.rpc('join_waitlist', {
      p_slot_id: slotId,
      p_user_id: userId,
    });
    if (error) throw new BadRequestException(error.message);
    const result = data as { error?: string };
    if (result?.error) throw new BadRequestException(result.error);
    return result;
  }

  async leaveWaitlist(token: string, userId: string, slotId: string) {
    const client = this.supabase.createClient(token);
    const { data, error } = await client.rpc('leave_waitlist', {
      p_slot_id: slotId,
      p_user_id: userId,
    });
    if (error) throw new BadRequestException(error.message);
    const result = data as { error?: string };
    if (result?.error) throw new BadRequestException(result.error);
    return { success: true };
  }

  async listMyWaitlist(token: string, userId: string) {
    const client = this.supabase.createClient(token);
    const rows = assertNoError(
      await client
        .from('booking_waitlist')
        .select(
          'id, created_at, slot:booking_slots(*, ' +
            'dive_site:dive_sites(id, name, slug), operator:operators(id, slug, name))',
        )
        .eq('user_id', userId)
        .order('created_at', { ascending: false })
        .limit(500),
    );
    return rows ?? [];
  }

  // ─── Public slot browsing (diver-facing) ────────────────────────────────

  async browseSlots(token: string | null, query: SlotQueryDto) {
    const client = token
      ? this.supabase.createClient(token)
      : this.supabase.anonClient();
    const fromDate = query.from_date ?? new Date().toISOString().split('T')[0];
    let q = client
      .from('booking_slots')
      .select('*, operator:operators(id, slug, name), dive_site:dive_sites(id, name, slug, location)')
      .eq('is_active', true)
      .gte('trip_date', fromDate);

    if (query.to_date) q = q.lte('trip_date', query.to_date);
    if (query.operator_id) q = q.eq('operator_id', query.operator_id);
    if (query.lat != null && query.lng != null) {
      // Location radius filtering requires a PostGIS RPC (ST_DWithin) and is
      // not yet wired; for now lat/lng only narrows to slots that have a
      // pinned dive site. radius_km stays on the DTO for forward-compat.
      q = q.not('dive_site_id', 'is', null);
    }

    return assertNoError(
      await q
        .order('trip_date', { ascending: true })
        .order('depart_at', { ascending: true })
        .limit(query.limit ?? 200),
    );
  }

  // ─── Bookings (diver-facing) ────────────────────────────────────────────

  async createBooking(token: string, userId: string, dto: CreateBookingDto) {
    const client = this.supabase.createClient(token);

    // Fetch slot with operator_id
    const slot = await client
      .from('booking_slots')
      .select('*, operator:operators!inner(id)')
      .eq('id', dto.slot_id)
      .single();

    if (slot.error || !slot.data) throw new NotFoundException('Slot not found');

    const slotData = slot.data as Record<string, unknown>;
    const operatorId = (slotData['operator'] as Record<string, unknown>)?.['id'] as string;

    // Call the SECURITY DEFINER function
    const { data, error } = await client.rpc('book_slot', {
      p_slot_id: dto.slot_id,
      p_user_id: userId,
      p_operator_id: operatorId,
      p_diver_name: dto.diver_name ?? null,
      p_diver_email: dto.diver_email ?? null,
      p_diver_phone: dto.diver_phone ?? null,
      p_seats: dto.seats ?? 1,
      p_credit_id: dto.credit_id ?? null,
      p_participant_kind: dto.participant_kind ?? 'diver',
    });

    if (error) throw new BadRequestException(error.message);

    const result = data as {
      error?: string;
      booking_id?: string;
      price_cents?: number;
      warnings?: unknown;
    };
    if (result.error) throw new BadRequestException(result.error);

    // Paid seats: charge the centre's own Stripe account when it connected one.
    // Otherwise the seat is confirmed and the diver pays at the centre, which
    // is the pilot default — a booking must never be stranded waiting for a
    // payment nobody can take.
    let checkoutUrl: string | null = null;
    let paymentMode: 'centre' | 'stripe' | 'credit' | 'free' = 'centre';
    if (result.price_cents && result.price_cents > 0) {
      const centreStripe = await this.payments.stripeFor(operatorId);
      const appUrl = this.configService.get<string>('APP_URL') ?? 'https://benthyo-app.pages.dev';
      if (centreStripe) {
        try {
          const session = await centreStripe.checkout.sessions.create({
            mode: 'payment',
            line_items: [
              {
                quantity: 1,
                price_data: {
                  currency: (slotData['currency'] as string) ?? 'eur',
                  unit_amount: result.price_cents,
                  product_data: { name: 'Dive departure' },
                },
              },
            ],
            client_reference_id: result.booking_id,
            metadata: { booking_id: result.booking_id!, slot_id: dto.slot_id },
            success_url: `${appUrl}/bookings?paid=1&booking=${result.booking_id}`,
            cancel_url: `${appUrl}/bookings`,
          });
          checkoutUrl = session.url;
          paymentMode = 'stripe';
          await this.supabase
            .serviceRole()
            .from('bookings')
            .update({ stripe_checkout_session_id: session.id })
            .eq('id', result.booking_id!);
        } catch (err) {
          this.logger.error(`Checkout session failed: ${(err as Error).message}`);
        }
      }
      if (!checkoutUrl) {
        await client.rpc('settle_at_centre', { p_booking_id: result.booking_id });
      }
    }

    return {
      booking_id: result.booking_id,
      price_cents: result.price_cents,
      payment_mode: paymentMode,
      checkout_url: checkoutUrl,
      warnings: result.warnings ?? [],
    };
  }

  /**
   * Called when the diver comes back from Stripe. The redirect itself proves
   * nothing, so the session is fetched from the centre's account and only a
   * session Stripe reports as paid confirms the booking.
   */
  async verifyPayment(token: string, userId: string, bookingId: string) {
    const client = this.supabase.createClient(token);
    const booking = assertNoError(
      await client
        .from('bookings')
        .select(
          'id, user_id, operator_id, status, stripe_checkout_session_id, price_cents',
        )
        .eq('id', bookingId)
        .maybeSingle(),
    ) as {
      id: string;
      user_id: string;
      operator_id: string;
      status: string;
      stripe_checkout_session_id: string | null;
      price_cents: number;
    } | null;

    if (!booking || booking.user_id !== userId) {
      throw new NotFoundException('Booking not found');
    }
    if (booking.status === 'confirmed') {
      return { status: 'confirmed' };
    }
    if (!booking.stripe_checkout_session_id) {
      return { status: booking.status };
    }

    const stripe = await this.payments.stripeFor(booking.operator_id);
    if (!stripe) throw new ServiceUnavailableException('Payments are not configured');

    const session = await stripe.checkout.sessions.retrieve(
      booking.stripe_checkout_session_id,
    );
    if (session.payment_status !== 'paid') {
      return { status: booking.status, payment_status: session.payment_status };
    }
    // The amount was set from this booking's price when the session was
    // created; refuse anything that does not match rather than trust the
    // redirect.
    if (session.amount_total !== booking.price_cents) {
      throw new BadRequestException('Paid amount does not match the booking');
    }

    assertNoError(
      await this.supabase
        .serviceRole()
        .from('bookings')
        .update({
          status: 'confirmed',
          payment_mode: 'stripe',
          paid_at: new Date().toISOString(),
          stripe_checkout_session_id: null,
        })
        .eq('id', bookingId)
        .eq('status', 'pending_payment'),
    );
    return { status: 'confirmed' };
  }

  async listMyBookings(token: string, userId: string) {
    const client = this.supabase.createClient(token);
    return assertNoError(
      await client
        .from('bookings')
        .select(
          '*, slot:booking_slots(*, dive_site:dive_sites(id, name, slug)), ' +
            'operator:operators(id, slug, name)',
        )
        .eq('user_id', userId)
        .order('created_at', { ascending: false })
        .limit(500),
    );
  }

  async getBooking(token: string, userId: string, bookingId: string) {
    const client = this.supabase.createClient(token);
    const data = assertNoError(
      await client
        .from('bookings')
        .select('*, slot:booking_slots(*), operator:operators(id, slug, name)')
        .eq('id', bookingId)
        .maybeSingle(),
    );
    if (!data) throw new NotFoundException('Booking not found');

    // Only the booking owner or operator members can view
    const record = data as Record<string, unknown>;
    if (record.user_id !== userId) {
      const isOpMember = await client
        .from('operator_users')
        .select('id')
        .eq('operator_id', record.operator_id)
        .eq('user_id', userId)
        .maybeSingle();
      if (isOpMember.error || !isOpMember.data) {
        throw new NotFoundException('Booking not found');
      }
    }

    return data;
  }

  async cancelBooking(token: string, userId: string, bookingId: string) {
    const client = this.supabase.createClient(token);
    const existing = assertNoError(
      await client
        .from('bookings')
        .select('id, status')
        .eq('id', bookingId)
        .maybeSingle(),
    ) as { id: string; status: string } | null;
    // Idempotent: cancelling an already-cancelled booking succeeds instead of
    // returning a 400 that the client reads as a failure.
    if (existing?.status === 'cancelled') {
      return { success: true };
    }
    const { data, error } = await client.rpc('cancel_booking', {
      p_booking_id: bookingId,
    });
    if (error) throw new BadRequestException(error.message);
    const result = data as { error?: string };
    if (result.error) throw new BadRequestException(result.error);
    return { success: true };
  }

  /**
   * Reconciles stale Checkout holds against the centre's own Stripe account.
   *
   * A centre's Checkout sessions carry no webhook we can verify (each centre
   * has its own signing secret), so a diver who pays and then closes the app
   * before the redirect comes back would have the seat cancelled by the
   * expiry job even though the money was taken. This runs first: a paid
   * session is confirmed, an expired one is cancelled, and anything still
   * open is left for `expire_unpaid_bookings`. Service-role only.
   */
  async reconcilePendingCheckouts(
    maxAgeMinutes = 30,
  ): Promise<{ checked: number; confirmed: number; cancelled: number }> {
    const admin = this.supabase.serviceRole();
    const cutoff = new Date(Date.now() - maxAgeMinutes * 60_000).toISOString();
    const rows = assertNoError(
      await admin
        .from('bookings')
        .select('id, operator_id, price_cents, stripe_checkout_session_id')
        .eq('status', 'pending_payment')
        .not('stripe_checkout_session_id', 'is', null)
        .lt('created_at', cutoff),
    ) as Array<{
      id: string;
      operator_id: string;
      price_cents: number;
      stripe_checkout_session_id: string;
    }>;

    let checked = 0;
    let confirmed = 0;
    let cancelled = 0;

    for (const row of rows ?? []) {
      checked += 1;
      const stripe = await this.payments.stripeFor(row.operator_id);
      if (!stripe) continue;
      try {
        const session = await stripe.checkout.sessions.retrieve(
          row.stripe_checkout_session_id,
        );
        if (
          session.payment_status === 'paid' &&
          session.amount_total === row.price_cents
        ) {
          const res = await admin
            .from('bookings')
            .update({
              status: 'confirmed',
              payment_mode: 'stripe',
              paid_at: new Date().toISOString(),
              stripe_checkout_session_id: null,
            })
            .eq('id', row.id)
            .eq('status', 'pending_payment')
            .select('id');
          if (!res.error && ((res.data as unknown[] | null)?.length ?? 0) > 0) {
            confirmed += 1;
          }
        } else if (session.status === 'expired') {
          const { data } = await admin.rpc('cancel_booking', {
            p_booking_id: row.id,
          });
          if (!(data as { error?: string } | null)?.error) cancelled += 1;
        }
      } catch (err) {
        this.logger.warn(
          `Checkout reconcile: booking ${row.id} could not be checked: ${(err as Error).message}`,
        );
      }
    }

    if (checked > 0) {
      this.logger.log(
        `Checkout reconcile: checked ${checked}, confirmed ${confirmed}, cancelled ${cancelled}`,
      );
    }
    return { checked, confirmed, cancelled };
  }
}
