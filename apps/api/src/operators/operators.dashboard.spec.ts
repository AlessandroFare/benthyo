import { OperatorsService } from './operators.service';
import { SupabaseService } from '../database/supabase.service';

describe('OperatorsService.getDashboardKpis', () => {
  const topSpecies = Array.from({ length: 5 }, (_, i) => ({
    species_id: `sp-${i}`,
    common_name: `Species ${i}`,
    scientific_name: `Species scientific ${i}`,
    sighting_count: 10 - i,
  }));

  const kpis = {
    total_customers: 10,
    dives_in_window: 7,
    active_sites: 3,
    top_species: topSpecies,
  };

  const chain = (result: unknown) => {
    const builder: Record<string, unknown> = {};
    for (const method of ['select', 'eq', 'in', 'order', 'limit']) {
      builder[method] = jest.fn().mockReturnValue(builder);
    }
    Object.assign(builder, {
      then: (resolve: (v: unknown) => void) => Promise.resolve(result).then(resolve),
    });
    return builder;
  };

  const sightingsBuilder = () => {
    let count = 100;
    const builder: Record<string, unknown> = {};
    builder.select = jest.fn().mockReturnValue(builder);
    builder.in = jest.fn().mockReturnValue(builder);
    builder.gte = jest.fn().mockImplementation(() => {
      count = 12;
      return builder;
    });
    builder.lt = jest.fn().mockImplementation(() => {
      count = 10;
      return builder;
    });
    Object.assign(builder, {
      then: (resolve: (v: unknown) => void) =>
        Promise.resolve({ data: null, error: null, count }).then(resolve),
    });
    return builder;
  };

  it('reports the real species total and sightings this month', async () => {
    const rpc = jest.fn((name: string) => {
      if (name === 'operator_kpis') return Promise.resolve({ data: kpis, error: null });
      if (name === 'operator_dives_by_site') {
        return Promise.resolve({
          data: [{ site_id: 'site-1', name: 'Blue Hole', dive_count: 4 }],
          error: null,
        });
      }
      if (name === 'operator_species_ranked') {
        return Promise.resolve({ data: [{ total_count: 42 }], error: null });
      }
      return Promise.resolve({ data: null, error: null });
    });

    const client = {
      rpc,
      from: jest.fn((table: string) =>
        table === 'sightings'
          ? sightingsBuilder()
          : chain({ data: [{ dive_site_id: 'site-1' }], error: null }),
      ),
    };

    const supabase = { createClient: jest.fn().mockReturnValue(client) };
    const service = new OperatorsService(supabase as unknown as SupabaseService);

    const result = await service.getDashboardKpis('jwt', 'op-1');

    expect(result.total_species).toBe(42);
    expect(result.sightings_this_month).toBe(12);
    expect(result.sighting_change_pct).toBe(20);
    expect(result.total_sightings).toBe(100);
  });
});
