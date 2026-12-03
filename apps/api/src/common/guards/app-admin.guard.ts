import {
  CanActivate,
  ExecutionContext,
  ForbiddenException,
  Injectable,
  UnauthorizedException,
} from '@nestjs/common';
import { SupabaseService } from '../../database/supabase.service';
import { AuthenticatedRequest } from '../types/request.interface';

/**
 * Requires the caller to be a platform admin (`is_app_admin()`).
 *
 * The admin routes use the service role to hard-delete, prune and moderate
 * across tenants, so a plain authenticated JWT is not enough. `is_app_admin()`
 * reads `app_metadata.is_admin` from the caller's JWT, so the RPC is called
 * with the caller's own token, never the service role.
 */
@Injectable()
export class AppAdminGuard implements CanActivate {
  constructor(private readonly supabase: SupabaseService) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const request = context.switchToHttp().getRequest<AuthenticatedRequest>();
    if (!request.user?.id || !request.accessToken) {
      throw new UnauthorizedException('Authentication required');
    }

    const client = this.supabase.createClient(request.accessToken);
    const { data, error } = await client.rpc('is_app_admin');
    if (error || data !== true) {
      throw new ForbiddenException('Admin access required');
    }
    return true;
  }
}
