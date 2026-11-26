import { SupabaseService } from '../database/supabase.service';
import { WaiversService } from './waivers.service';

describe('WaiversService.upsertForOperator', () => {
  const makeClient = () => {
    const inserted: Array<Record<string, unknown>> = [];
    const from = jest.fn(() => {
      let op = '';
      const builder: Record<string, unknown> = {};
      for (const method of ['select', 'eq', 'update', 'insert', 'order', 'limit']) {
        builder[method] = jest.fn((arg?: unknown) => {
          if (!op) op = method;
          if (method === 'insert') inserted.push(arg as Record<string, unknown>);
          return builder;
        });
      }
      builder.maybeSingle = jest.fn(() =>
        Promise.resolve(
          op === 'select' ? { data: { version: 2 }, error: null } : { data: null, error: null },
        ),
      );
      builder.single = jest.fn(() =>
        Promise.resolve({ data: { id: 'waiver-3', version: 3 }, error: null }),
      );
      Object.assign(builder, {
        then: (resolve: (v: unknown) => void) =>
          Promise.resolve({ data: null, error: null }).then(resolve),
      });
      return builder;
    });
    return { client: { from }, inserted };
  };

  it('publishes the next version instead of always 1', async () => {
    const { client, inserted } = makeClient();
    const supabase = { createClient: jest.fn().mockReturnValue(client) };
    const service = new WaiversService(supabase as unknown as SupabaseService);

    await service.upsertForOperator('jwt', 'op-1', { title: 'New waiver', body: 'Body' });

    expect(inserted).toHaveLength(1);
    expect(inserted[0].version).toBe(3);
  });
});
