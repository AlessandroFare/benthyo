import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { SupabaseService } from '../database/supabase.service';
import { assertNoError } from '../common/utils/supabase-error.util';
import {
  BlockUserDto,
  CreateFeedPostDto,
  CreateReportDto,
  SendMessageDto,
} from './dto/social.dto';

@Injectable()
export class SocialService {
  constructor(private readonly supabase: SupabaseService) {}

  private orderedPair(userId: string, otherId: string): [string, string] {
    if (userId === otherId) {
      throw new BadRequestException('Cannot message yourself');
    }
    return userId < otherId ? [userId, otherId] : [otherId, userId];
  }

  async listConversations(token: string, userId: string) {
    const client = this.supabase.createClient(token);
    const rows = assertNoError(
      await client
        .from('buddy_conversations')
        .select('*')
        .or(`participant_a.eq.${userId},participant_b.eq.${userId}`)
        .order('last_message_at', { ascending: false, nullsFirst: false }),
    );
    const blocked = await this.blockedIds(client, userId);
    if (blocked.size === 0) return rows;
    return (rows ?? []).filter(
      (conv: { participant_a: string; participant_b: string }) =>
        !blocked.has(
          conv.participant_a === userId
            ? conv.participant_b
            : conv.participant_a,
        ),
    );
  }

  async getOrCreateConversation(token: string, userId: string, otherId: string) {
    const [a, b] = this.orderedPair(userId, otherId);
    const client = this.supabase.createClient(token);

    const existing = assertNoError(
      await client
        .from('buddy_conversations')
        .select('*')
        .eq('participant_a', a)
        .eq('participant_b', b)
        .maybeSingle(),
    );
    if (existing) return existing;

    return assertNoError(
      await client
        .from('buddy_conversations')
        .insert({ participant_a: a, participant_b: b })
        .select('*')
        .single(),
    );
  }

  async listMessages(token: string, userId: string, conversationId: string) {
    const client = this.supabase.createClient(token);
    await this.assertParticipant(client, userId, conversationId);

    return assertNoError(
      await client
        .from('buddy_messages')
        .select('*, sender:users(id, username, full_name, avatar_url)')
        .eq('conversation_id', conversationId)
        .order('created_at', { ascending: true })
        .limit(100),
    );
  }

  async sendMessage(token: string, userId: string, dto: SendMessageDto) {
    const client = this.supabase.createClient(token);
    if (await this.blockExists(client, userId, dto.recipient_id)) {
      throw new ForbiddenException('Messaging is blocked for this diver');
    }
    const conv = await this.getOrCreateConversation(
      token,
      userId,
      dto.recipient_id,
    );

    return assertNoError(
      await client
        .from('buddy_messages')
        .insert({
          conversation_id: conv.id,
          sender_id: userId,
          body: dto.body.trim(),
        })
        .select('*, sender:users(id, username, full_name, avatar_url)')
        .single(),
    );
  }

  async listFeed(token: string | undefined, limit = 30) {
    const client = token
      ? this.supabase.createClient(token)
      : this.supabase.anonClient();

    return assertNoError(
      await client
        .from('social_feed_posts')
        .select(
          '*, user:users(id, username, full_name, avatar_url), site:dive_sites(name, slug)',
        )
        .order('created_at', { ascending: false })
        .limit(Math.min(limit, 50)),
    );
  }

  async createFeedPost(token: string, userId: string, dto: CreateFeedPostDto) {
    const client = this.supabase.createClient(token);
    return assertNoError(
      await client
        .from('social_feed_posts')
        .insert({
          user_id: userId,
          body: dto.body.trim(),
          dive_log_id: dto.dive_log_id ?? null,
          dive_site_id: dto.dive_site_id ?? null,
          photo_url: dto.photo_url ?? null,
        })
        .select(
          '*, user:users(id, username, full_name, avatar_url), site:dive_sites(name, slug)',
        )
        .single(),
    );
  }

  async listBlocks(token: string, userId: string) {
    const client = this.supabase.createClient(token);
    return assertNoError(
      await client
        .from('user_blocks')
        .select('blocked_id, created_at')
        .eq('blocker_id', userId)
        .order('created_at', { ascending: false }),
    );
  }

  async blockUser(token: string, userId: string, dto: BlockUserDto) {
    if (dto.blocked_id === userId) {
      throw new BadRequestException('Cannot block yourself');
    }
    const client = this.supabase.createClient(token);
    return assertNoError(
      await client
        .from('user_blocks')
        .upsert(
          { blocker_id: userId, blocked_id: dto.blocked_id },
          { onConflict: 'blocker_id,blocked_id', ignoreDuplicates: true },
        )
        .select('blocked_id, created_at')
        .maybeSingle(),
    );
  }

  async unblockUser(token: string, userId: string, blockedId: string) {
    const client = this.supabase.createClient(token);
    assertNoError(
      await client
        .from('user_blocks')
        .delete()
        .eq('blocker_id', userId)
        .eq('blocked_id', blockedId),
    );
    return { blocked: false };
  }

  async reportContent(token: string, userId: string, dto: CreateReportDto) {
    const client = this.supabase.createClient(token);
    return assertNoError(
      await client
        .from('content_reports')
        .insert({
          reporter_id: userId,
          target_type: dto.target_type,
          target_id: dto.target_id,
          reason: dto.reason,
          details: dto.details?.trim() || null,
        })
        .select('id, status, created_at')
        .single(),
    );
  }

  private async blockedIds(
    client: ReturnType<SupabaseService['createClient']>,
    userId: string,
  ): Promise<Set<string>> {
    const rows = assertNoError(
      await client
        .from('user_blocks')
        .select('blocker_id, blocked_id')
        .or(`blocker_id.eq.${userId},blocked_id.eq.${userId}`),
    );
    return new Set<string>(
      (rows ?? []).map(
        (row: { blocker_id: string; blocked_id: string }) =>
          row.blocker_id === userId ? row.blocked_id : row.blocker_id,
      ),
    );
  }

  private async blockExists(
    client: ReturnType<SupabaseService['createClient']>,
    a: string,
    b: string,
  ): Promise<boolean> {
    const rows = assertNoError(
      await client
        .from('user_blocks')
        .select('blocker_id')
        .or(
          `and(blocker_id.eq.${a},blocked_id.eq.${b}),` +
            `and(blocker_id.eq.${b},blocked_id.eq.${a})`,
        )
        .limit(1),
    );
    return (rows ?? []).length > 0;
  }

  private async assertParticipant(
    client: ReturnType<SupabaseService['createClient']>,
    userId: string,
    conversationId: string,
  ): Promise<void> {
    const conv = assertNoError(
      await client
        .from('buddy_conversations')
        .select('id')
        .eq('id', conversationId)
        .or(`participant_a.eq.${userId},participant_b.eq.${userId}`)
        .maybeSingle(),
    );
    if (!conv) throw new NotFoundException('Conversation not found');
  }
}
