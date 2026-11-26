import { OperatorsService } from './operators.service';
import { SupabaseService } from '../database/supabase.service';

describe('OperatorsService analytics fan-out', () => {
  const deferredRpc = () => {
    const resolvers: Array<(value: unknown) => void> = [];
    const rpc = jest.fn(
      () =>
        new Promise((resolve) => {
          resolvers.push(resolve);
        }),
    );
    return { rpc, resolvers };
  };

  it('starts all four analytics RPCs before awaiting any of them', async () => {
    const { rpc, resolvers } = deferredRpc();
    const supabase = { createClient: jest.fn().mockReturnValue({ rpc }) };
    const service = new OperatorsService(supabase as unknown as SupabaseService);

    const pending = service.getAnalyticsBundle('jwt', 'op-1');
    await new Promise((resolve) => setImmediate(resolve));

    expect(rpc).toHaveBeenCalledTimes(4);

    resolvers.forEach((resolve) => resolve({ data: [], error: null }));
    await expect(pending).resolves.toBeDefined();
  });

  it('starts both chart RPCs before awaiting either of them', async () => {
    const { rpc, resolvers } = deferredRpc();
    const supabase = { createClient: jest.fn().mockReturnValue({ rpc }) };
    const service = new OperatorsService(supabase as unknown as SupabaseService);

    const pending = service.getDashboardCharts('jwt', 'op-1');
    await new Promise((resolve) => setImmediate(resolve));

    expect(rpc).toHaveBeenCalledTimes(2);

    resolvers.forEach((resolve) => resolve({ data: [], error: null }));
    await expect(pending).resolves.toBeDefined();
  });
});
