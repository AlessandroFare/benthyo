import { BookingsService } from './bookings.service';
import { SupabaseService } from '../database/supabase.service';
import { SlotQueryDto } from './dto/bookings.dto';

describe('BookingsService.browseSlots', () => {
  const slot = { id: 'slot-1', trip_date: '2026-12-01' };

  const chain = (result: unknown) => {
    const builder: Record<string, unknown> = {};
    for (const method of ['select', 'eq', 'gte', 'lte', 'not', 'order', 'limit']) {
      builder[method] = jest.fn().mockReturnValue(builder);
    }
    Object.assign(builder, {
      then: (resolve: (v: unknown) => void) => Promise.resolve(result).then(resolve),
    });
    return builder;
  };

  it('serves public slot browsing without a user token', async () => {
    const supabase = {
      createClient: jest.fn((token: string) => {
        if (!token) throw new Error('Access token is required');
        return { from: jest.fn() };
      }),
      anonClient: jest.fn().mockReturnValue({
        from: jest.fn().mockReturnValue(chain({ data: [slot], error: null })),
      }),
    };

    const service = new BookingsService(
      supabase as unknown as SupabaseService,
      { get: jest.fn() } as never,
      {} as never,
    );

    await expect(
      service.browseSlots(null, Object.assign(new SlotQueryDto(), {})),
    ).resolves.toEqual([slot]);
    expect(supabase.anonClient).toHaveBeenCalled();
    expect(supabase.createClient).not.toHaveBeenCalled();
  });

  it('uses the caller token when one is supplied', async () => {
    const supabase = {
      createClient: jest.fn().mockReturnValue({
        from: jest.fn().mockReturnValue(chain({ data: [slot], error: null })),
      }),
      anonClient: jest.fn(),
    };

    const service = new BookingsService(
      supabase as unknown as SupabaseService,
      { get: jest.fn() } as never,
      {} as never,
    );

    await expect(
      service.browseSlots('jwt-token', Object.assign(new SlotQueryDto(), {})),
    ).resolves.toEqual([slot]);
    expect(supabase.createClient).toHaveBeenCalledWith('jwt-token');
    expect(supabase.anonClient).not.toHaveBeenCalled();
  });
});
