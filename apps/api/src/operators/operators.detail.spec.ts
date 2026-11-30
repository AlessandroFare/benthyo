import { NotFoundException } from '@nestjs/common';
import { OperatorsService } from './operators.service';
import { SupabaseService } from '../database/supabase.service';

type QueryResult = { data: unknown; error: unknown; count?: number | null };

const query = (result: QueryResult) => {
  const builder: Record<string, unknown> = {};
  for (const method of ['select', 'eq', 'in', 'order', 'limit', 'not']) {
    builder[method] = jest.fn().mockReturnValue(builder);
  }
  builder.maybeSingle = jest.fn().mockResolvedValue(result);
  builder.then = (resolve: (value: QueryResult) => unknown) =>
    Promise.resolve(result).then(resolve);
  return builder;
};

const serviceWith = (tables: Record<string, QueryResult>) => {
  const from = jest.fn((table: string) => {
    const result = tables[table];
    if (!result) throw new Error(`Unexpected table ${table}`);
    return query(result);
  });
  const supabase = {
    serviceRole: jest.fn().mockReturnValue({ from }),
  };
  return new OperatorsService(supabase as unknown as SupabaseService);
};

describe('OperatorsService.getCustomerDetail', () => {
  const tables = (): Record<string, QueryResult> => ({
    operator_dive_sites: { data: [{ dive_site_id: 'site-1' }], error: null },
    users: {
      data: {
        id: 'user-1',
        username: 'ada@example.com',
        full_name: 'Ada Lovelace',
        certification_level: 'AOW',
        created_at: '2025-01-02T00:00:00Z',
        updated_at: '2026-11-01T00:00:00Z',
      },
      error: null,
    },
    dive_logs: {
      data: [
        {
          id: 'dive-1',
          dive_date: '2026-11-01',
          max_depth_m: '18.5',
          duration_min: '42',
          dive_sites: { name: 'Blue Hole' },
        },
      ],
      error: null,
      count: 37,
    },
    bookings: { data: null, error: null, count: 2 },
    sightings: {
      data: [
        {
          species_id: 'sp-1',
          observed_at: '2026-11-01',
          species: { id: 'sp-1', scientific_name: 'Chelonia mydas', common_name: 'Green turtle' },
        },
        {
          species_id: 'sp-1',
          observed_at: '2026-11-03',
          species: { id: 'sp-1', scientific_name: 'Chelonia mydas', common_name: 'Green turtle' },
        },
        {
          species_id: 'sp-2',
          observed_at: '2026-10-01',
          species: { id: 'sp-2', scientific_name: 'Mola mola', common_name: null },
        },
      ],
      error: null,
    },
  });

  it('returns the real dive total and deduped species seen', async () => {
    const service = serviceWith(tables());

    const result = await service.getCustomerDetail('op-1', 'user-1');

    expect(result.total_dives).toBe(37);
    expect(result.no_show_count).toBe(2);
    expect(result.first_name).toBe('Ada');
    expect(result.last_name).toBe('Lovelace');
    expect(result.email).toBe('ada@example.com');
    expect(result.created_at).toBe('2025-01-02T00:00:00Z');
    expect(result.recent_dives).toEqual([
      {
        id: 'dive-1',
        dive_site_name: 'Blue Hole',
        dive_date: '2026-11-01',
        max_depth_m: 18.5,
        duration_min: 42,
        verifiable: false,
        verified_at: undefined,
        verified_by_operator_id: undefined,
      },
    ]);
    expect(result.species_seen).toEqual([
      { id: 'sp-1', name: 'Green turtle', sighting_count: 2, last_seen_at: '2026-11-03' },
      { id: 'sp-2', name: 'Mola mola', sighting_count: 1, last_seen_at: '2026-10-01' },
    ]);
  });

  it('404s when the user does not exist', async () => {
    const data = tables();
    data.users = { data: null, error: null };
    const service = serviceWith(data);

    await expect(service.getCustomerDetail('op-1', 'missing')).rejects.toBeInstanceOf(
      NotFoundException,
    );
  });
});

describe('OperatorsService.getSpeciesDetail', () => {
  const tables = (): Record<string, QueryResult> => ({
    species: {
      data: {
        id: 'sp-1',
        scientific_name: 'Chelonia mydas',
        common_name: 'Green turtle',
        image_url: 'turtle.jpg',
        class_name: 'Reptilia',
        order_name: 'Testudines',
      },
      error: null,
    },
    operator_dive_sites: {
      data: [{ dive_site_id: 'site-1' }, { dive_site_id: 'site-2' }, { dive_site_id: 'site-3' }],
      error: null,
    },
    species_dive_site_stats: {
      data: [
        {
          dive_site_id: 'site-1',
          sighting_count: 3,
          last_seen_at: '2026-05-01',
          avg_depth_m: '10',
          best_season: [5, 6],
        },
        {
          dive_site_id: 'site-2',
          sighting_count: 1,
          last_seen_at: '2026-07-01',
          avg_depth_m: 20,
          best_season: [6, 7],
        },
        {
          dive_site_id: 'site-3',
          sighting_count: 0,
          last_seen_at: null,
          avg_depth_m: null,
          best_season: null,
        },
      ],
      error: null,
    },
    dive_sites: {
      data: [
        { id: 'site-1', name: 'Blue Hole' },
        { id: 'site-2', name: 'Canyon' },
      ],
      error: null,
    },
  });

  it('aggregates operator-scoped stats and maps species columns', async () => {
    const service = serviceWith(tables());

    const result = await service.getSpeciesDetail('op-1', 'sp-1');

    expect(result.sighting_count).toBe(4);
    expect(result.site_count).toBe(2);
    expect(result.avg_depth_m).toBe(12.5);
    expect(result.last_seen_at).toBe('2026-07-01');
    expect(result.best_months).toEqual([5, 6, 7]);
    expect(result.photo_url).toBe('turtle.jpg');
    expect(result.class).toBe('Reptilia');
    expect(result.order).toBe('Testudines');
    expect(result.top_sites).toEqual([
      { id: 'site-1', name: 'Blue Hole', count: 3 },
      { id: 'site-2', name: 'Canyon', count: 1 },
    ]);
  });

  it('404s when the species does not exist', async () => {
    const data = tables();
    data.species = { data: null, error: null };
    const service = serviceWith(data);

    await expect(service.getSpeciesDetail('op-1', 'missing')).rejects.toBeInstanceOf(
      NotFoundException,
    );
  });
});
