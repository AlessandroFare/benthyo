import {
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { SupabaseService } from '../database/supabase.service';
import { assertNoError } from '../common/utils/supabase-error.util';

/** A request to manage a listed dive centre, awaiting a moderator. */
interface OperatorClaimRow {
  id: string;
  operator_id: string;
  claimant_id: string;
  role_title: string;
  status: string;
}

@Injectable()
export class OperatorClaimsService {
  constructor(private readonly supabase: SupabaseService) {}

  /**
   * The review queue. Moderators are `users.taxonomy_expert`, the role the
   * site-submission and marketplace queues already use.
   */
  async listOpenForModerator(token: string, userId: string) {
    const client = this.supabase.createClient(token);
    await this.assertModerator(client, userId);

    return assertNoError(
      await client
        .from('operator_claims')
        .select(
          'id, operator_id, role_title, full_name, email, phone, evidence, status, created_at, operator:operators(id, name, slug), claimant:users!operator_claims_claimant_id_fkey(username, full_name)',
        )
        .eq('status', 'open')
        .order('created_at', { ascending: true })
        .limit(50),
    );
  }

  async resolve(
    token: string,
    userId: string,
    claimId: string,
    action: 'approve' | 'reject',
    note?: string,
  ) {
    const client = this.supabase.createClient(token);
    await this.assertModerator(client, userId);

    const claim = assertNoError(
      await client
        .from('operator_claims')
        .select('*')
        .eq('id', claimId)
        .maybeSingle(),
    ) as OperatorClaimRow | null;

    if (!claim || claim.status !== 'open') {
      throw new NotFoundException('Open claim not found');
    }

    const reviewed = {
      reviewer_id: userId,
      reviewed_at: new Date().toISOString(),
      review_note: note ?? null,
    };

    if (action === 'reject') {
      return assertNoError(
        await client
          .from('operator_claims')
          .update({ ...reviewed, status: 'rejected' })
          .eq('id', claimId)
          .select('*')
          .single(),
      );
    }

    // Granting ownership is privileged: the approving moderator is not a member
    // of the centre, so the membership row is written with the service role.
    const admin = this.supabase.serviceRole();

    const owners = assertNoError(
      await admin
        .from('operator_users')
        .select('user_id')
        .eq('operator_id', claim.operator_id)
        .eq('role', 'owner')
        .limit(1),
    ) as { user_id: string }[];

    if (owners.length > 0) {
      throw new ConflictException('This centre already has an owner');
    }

    assertNoError(
      await admin.from('operator_users').insert({
        operator_id: claim.operator_id,
        user_id: claim.claimant_id,
        role: 'owner',
      }),
    );

    return assertNoError(
      await client
        .from('operator_claims')
        .update({ ...reviewed, status: 'approved' })
        .eq('id', claimId)
        .select('*')
        .single(),
    );
  }

  private async assertModerator(
    client: ReturnType<SupabaseService['createClient']>,
    userId: string,
  ) {
    const profile = assertNoError(
      await client
        .from('users')
        .select('taxonomy_expert')
        .eq('id', userId)
        .single(),
    );
    if (!profile?.taxonomy_expert) {
      throw new ForbiddenException('Moderator role required');
    }
  }
}
