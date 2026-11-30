import { BadRequestException, NotFoundException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { BookingsService } from './bookings.service';
import { PaymentsService } from '../payments/payments.service';
import { SupabaseService } from '../database/supabase.service';

// The centre's own Stripe account is mocked by PaymentsService.stripeFor; no
// network, no platform Stripe key. A slot with no centre key settles at the
// desk instead of stranding the seat.
const mockSessionsCreate = jest.fn();

describe('BookingsService', () => {
  let service: BookingsService;
  let supabase: jest.Mocked<Pick<SupabaseService, 'createClient' | 'serviceRole'>>;
  let config: jest.Mocked<Pick<ConfigService, 'get'>>;
  let payments: jest.Mocked<Pick<PaymentsService, 'stripeFor'>>;

  const mockUser = 'user-1';
  const mockSlot = 'slot-1';
  const mockOperator = 'op-1';

  const buildClient = (overrides: Record<string, unknown> = {}) => {
    const rpc = jest.fn().mockImplementation((fnName: string, _args: unknown) => {
      if (fnName === 'book_slot') {
        return {
          data: {
            booking_id: 'b-1',
            price_cents: 0,
            currency: 'eur',
            status: 'confirmed',
            ...overrides,
          },
          error: null,
        };
      }
      return { data: null, error: null };
    });

    const singleResult = {
      data: { id: mockSlot, operator: { id: mockOperator }, currency: 'eur', ...overrides },
      error: null,
    };
    const selectBuilder = {
      select: jest.fn().mockReturnThis(),
      eq: jest.fn().mockReturnThis(),
      gte: jest.fn().mockReturnThis(),
      lte: jest.fn().mockReturnThis(),
      not: jest.fn().mockReturnThis(),
      order: jest.fn().mockReturnThis(),
      maybeSingle: jest.fn().mockResolvedValue({ data: null, error: null }),
      single: jest.fn().mockResolvedValue(singleResult),
    };

    return {
      from: jest.fn(() => selectBuilder),
      rpc,
    };
  };

  const serviceRoleClient = () => ({
    from: jest.fn(() => ({
      update: jest.fn().mockReturnThis(),
      eq: jest.fn().mockReturnThis(),
    })),
  });

  beforeEach(() => {
    supabase = {
      createClient: jest.fn(),
      serviceRole: jest.fn().mockReturnValue(serviceRoleClient()),
    };
    config = { get: jest.fn() };
    payments = { stripeFor: jest.fn().mockResolvedValue(null) };
    (supabase.createClient as jest.Mock).mockReturnValue(buildClient());
    service = new BookingsService(
      supabase as unknown as SupabaseService,
      config as unknown as ConfigService,
      payments as unknown as PaymentsService,
    );
  });

  const newService = () =>
    new BookingsService(
      supabase as unknown as SupabaseService,
      config as unknown as ConfigService,
      payments as unknown as PaymentsService,
    );

  describe('createBooking', () => {
    it('calls book_slot RPC with the participant kind', async () => {
      const client = buildClient();
      (supabase.createClient as jest.Mock).mockReturnValue(client);

      await service.createBooking('token', mockUser, {
        slot_id: mockSlot,
        participant_kind: 'discover',
      });

      const callArgs = (client.rpc as jest.Mock).mock.calls[0][1];
      expect(callArgs.p_slot_id).toBe(mockSlot);
      expect(callArgs.p_user_id).toBe(mockUser);
      expect(callArgs.p_operator_id).toEqual(expect.any(String));
      expect(callArgs.p_participant_kind).toBe('discover');
    });

    it('confirms a free slot with no payment', async () => {
      const client = buildClient({ price_cents: 0, status: 'confirmed' });
      (supabase.createClient as jest.Mock).mockReturnValue(client);

      const result = await service.createBooking('token', mockUser, { slot_id: mockSlot });
      expect(result.payment_mode).toBe('centre');
      expect(result.checkout_url).toBeNull();
      expect(payments.stripeFor).not.toHaveBeenCalled();
    });

    it('settles at the centre when no Stripe key is connected', async () => {
      const client = buildClient({ price_cents: 500, status: 'pending_payment' });
      const rpcSpy = client.rpc as jest.Mock;
      (supabase.createClient as jest.Mock).mockReturnValue(client);

      const result = await service.createBooking('token', mockUser, { slot_id: mockSlot });
      expect(result.payment_mode).toBe('centre');
      expect(result.checkout_url).toBeNull();
      expect(rpcSpy).toHaveBeenCalledWith('settle_at_centre', { p_booking_id: 'b-1' });
    });

    it('opens a Checkout Session on the centre account when it has a key', async () => {
      payments.stripeFor.mockResolvedValue({
        checkout: { sessions: { create: mockSessionsCreate } },
      } as never);
      mockSessionsCreate.mockResolvedValueOnce({
        id: 'cs_1',
        url: 'https://checkout.stripe.com/cs_1',
      });
      const client = buildClient({ price_cents: 500, status: 'pending_payment' });
      (supabase.createClient as jest.Mock).mockReturnValue(client);
      service = newService();

      const result = await service.createBooking('token', mockUser, { slot_id: mockSlot });
      expect(result.payment_mode).toBe('stripe');
      expect(result.checkout_url).toBe('https://checkout.stripe.com/cs_1');
    });

    it('throws when slot is not found', async () => {
      const client = buildClient();
      client.rpc = jest.fn().mockResolvedValue({ data: { error: 'Slot not found' }, error: null });
      (supabase.createClient as jest.Mock).mockReturnValue(client);

      await expect(service.createBooking('token', mockUser, { slot_id: mockSlot }))
        .rejects.toThrow(BadRequestException);
    });

    it('throws when the slot cannot be read', async () => {
      const client = buildClient();
      (client.from as jest.Mock).mockReturnValue({
        select: jest.fn().mockReturnThis(),
        eq: jest.fn().mockReturnThis(),
        single: jest.fn().mockResolvedValue({ data: null, error: { message: 'nope' } }),
      });
      (supabase.createClient as jest.Mock).mockReturnValue(client);

      await expect(service.createBooking('token', mockUser, { slot_id: mockSlot }))
        .rejects.toThrow(NotFoundException);
    });
  });

  describe('listMyBookings', () => {
    it('reads the caller\'s bookings', async () => {
      const client = buildClient();
      (supabase.createClient as jest.Mock).mockReturnValue(client);

      await service.listMyBookings('token', mockUser);
      expect(client.from).toHaveBeenCalledWith('bookings');
    });
  });

  describe('cancelBooking', () => {
    it('calls cancel_booking RPC', async () => {
      const client = buildClient();
      client.rpc = jest.fn().mockResolvedValue({ data: {}, error: null });
      (supabase.createClient as jest.Mock).mockReturnValue(client);

      await service.cancelBooking('token', mockUser, 'b-1');
      expect(client.rpc).toHaveBeenCalledWith('cancel_booking', {
        p_booking_id: 'b-1',
      });
    });
  });

  describe('verifyPayment', () => {
    const verifyClient = (booking: unknown) => {
      const builder = {
        select: jest.fn().mockReturnThis(),
        eq: jest.fn().mockReturnThis(),
        maybeSingle: jest.fn().mockResolvedValue({ data: booking, error: null }),
      };
      return { from: jest.fn(() => builder), rpc: jest.fn() };
    };
    const booking = {
      id: 'b-1',
      user_id: mockUser,
      operator_id: mockOperator,
      status: 'pending_payment',
      stripe_checkout_session_id: 'cs_1',
      price_cents: 500,
    };
    const stripeReporting = (amount_total: number) =>
      ({
        checkout: {
          sessions: {
            retrieve: jest
              .fn()
              .mockResolvedValue({ payment_status: 'paid', amount_total }),
          },
        },
      }) as never;

    it('confirms when Stripe reports the session paid for the booking amount', async () => {
      (supabase.createClient as jest.Mock).mockReturnValue(verifyClient(booking));
      payments.stripeFor.mockResolvedValue(stripeReporting(500));

      await expect(service.verifyPayment('t', mockUser, 'b-1')).resolves.toEqual({
        status: 'confirmed',
      });
    });

    it('refuses a paid session whose amount does not match the booking', async () => {
      (supabase.createClient as jest.Mock).mockReturnValue(verifyClient(booking));
      payments.stripeFor.mockResolvedValue(stripeReporting(100));

      await expect(service.verifyPayment('t', mockUser, 'b-1')).rejects.toThrow(
        BadRequestException,
      );
    });
  });
});
