import { ExecutionContext, ForbiddenException, UnauthorizedException } from '@nestjs/common';
import { AppAdminGuard } from './app-admin.guard';
import { SupabaseService } from '../../database/supabase.service';

describe('AppAdminGuard', () => {
  const context = (request: Record<string, unknown>): ExecutionContext =>
    ({
      switchToHttp: () => ({ getRequest: () => request }),
    }) as unknown as ExecutionContext;

  it('rejects a request with no user / token', async () => {
    const guard = new AppAdminGuard({} as unknown as SupabaseService);
    await expect(guard.canActivate(context({}))).rejects.toThrow(UnauthorizedException);
  });

  it('rejects a normal authenticated user (is_app_admin false)', async () => {
    const rpc = jest.fn().mockResolvedValue({ data: false, error: null });
    const supabase = { createClient: jest.fn(() => ({ rpc })) };
    const guard = new AppAdminGuard(supabase as unknown as SupabaseService);

    await expect(
      guard.canActivate(context({ user: { id: 'u1' }, accessToken: 'jwt' })),
    ).rejects.toThrow(ForbiddenException);
    expect(supabase.createClient).toHaveBeenCalledWith('jwt');
  });

  it('allows an app admin', async () => {
    const rpc = jest.fn().mockResolvedValue({ data: true, error: null });
    const supabase = { createClient: jest.fn(() => ({ rpc })) };
    const guard = new AppAdminGuard(supabase as unknown as SupabaseService);

    await expect(
      guard.canActivate(context({ user: { id: 'admin' }, accessToken: 'jwt' })),
    ).resolves.toBe(true);
  });
});
