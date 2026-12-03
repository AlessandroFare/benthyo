import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { SupabaseService } from '../database/supabase.service';
import { DiveLog } from '../database/database.types';
import { assertNoError } from '../common/utils/supabase-error.util';
import { paginated, PaginatedResult } from '../common/dto/pagination.dto';
import {
  CreateDiveLogDto,
  ListDiveLogsDto,
  SyncDiveLogsDto,
  UpdateDiveLogDto,
} from './dto/dive-log.dto';

@Injectable()
export class DiveLogsService {
  constructor(private readonly supabase: SupabaseService) {}

  /**
   * Columns the list returns. Everything except `profile_samples` (the dive
   * computer's depth/time array, which can be thousands of points per log and
   * is only ever shown on the detail screen) and the delete/import bookkeeping.
   */
  private static readonly LIST_COLUMNS =
    'id, user_id, dive_site_id, operator_id, dive_date, dive_number, ' +
    'entry_time, exit_time, max_depth_m, avg_depth_m, duration_min, ' +
    'water_temp_surface_c, water_temp_bottom_c, visibility_m, current_strength, ' +
    'tank_start_bar, tank_end_bar, tank_size_l, gas_mix, buddy_name, notes, ' +
    'rating, dive_type, media_urls, log_kind, training_course_id, ' +
    'synced_at, created_at, updated_at';

  async list(token: string, userId: string, query: ListDiveLogsDto): Promise<PaginatedResult<DiveLog>> {
    const client = this.supabase.createClient(token);

    const result = await client
      .from('dive_logs')
      .select(DiveLogsService.LIST_COLUMNS, { count: 'exact' })
      .eq('user_id', userId)
      .order('dive_date', { ascending: false })
      .range(query.offset, query.offset + query.limit - 1);

    if (result.error) assertNoError(result);

    return paginated(
      (result.data ?? []) as unknown as DiveLog[],
      result.count ?? 0,
      query.page,
      query.limit,
    );
  }

  async getById(token: string, userId: string, id: string): Promise<DiveLog> {
    const client = this.supabase.createClient(token);

    const log = assertNoError(
      await client
        .from('dive_logs')
        .select('*')
        .eq('id', id)
        .eq('user_id', userId)
        .maybeSingle(),
    );

    if (!log) throw new NotFoundException('Dive log not found');
    return log as DiveLog;
  }

  async create(token: string, userId: string, dto: CreateDiveLogDto): Promise<DiveLog> {
    const client = this.supabase.createClient(token);
    const { client_request_id, ...rest } = dto;

    const row: Record<string, unknown> = {
      ...rest,
      profile_samples: dto.profile_samples ?? null,
      user_id: userId,
      synced_at: new Date().toISOString(),
    };
    // Offline queue: the client-generated UUID becomes the row id. The upsert
    // makes a retried POST land on the same row instead of a 23505, so the
    // sync manager can re-send a batch it never saw acknowledged.
    if (client_request_id) {
      row.id = client_request_id;
      const log = assertNoError(
        await client
          .from('dive_logs')
          .upsert(row, { onConflict: 'id' })
          .select('*')
          .single(),
      ) as DiveLog;
      return log;
    }

    const log = assertNoError(
      await client.from('dive_logs').insert(row).select('*').single(),
    ) as DiveLog;

    return log;
  }

  async update(token: string, userId: string, id: string, dto: UpdateDiveLogDto): Promise<DiveLog> {
    const client = this.supabase.createClient(token);
    // Drop the offline idempotency key: an update must not rewrite the row id.
    const { client_request_id: _client_request_id, ...rest } = dto;

    const log = assertNoError(
      await client
        .from('dive_logs')
        .update({ ...rest, synced_at: new Date().toISOString() })
        .eq('id', id)
        .eq('user_id', userId)
        .select('*')
        .single(),
    ) as DiveLog;

    return log;
  }

  async remove(token: string, userId: string, id: string): Promise<{ deleted: true }> {
    const client = this.supabase.createClient(token);
    const deleted = assertNoError(
      await client
        .from('dive_logs')
        .delete()
        .eq('id', id)
        .eq('user_id', userId)
        .select('id'),
    ) as Array<{ id: string }>;
    if (!deleted || deleted.length === 0) {
      throw new NotFoundException('Dive log not found');
    }
    return { deleted: true };
  }

  async getStats(token: string, userId: string): Promise<Record<string, unknown>> {
    const client = this.supabase.createClient(token);
    return assertNoError(
      await client.rpc('user_dive_stats', { p_user_id: userId }),
    ) as Record<string, unknown>;
  }

  async sync(token: string, userId: string, dto: SyncDiveLogsDto): Promise<DiveLog[]> {
    const client = this.supabase.createClient(token);
    const synced: DiveLog[] = [];

    for (const logDto of dto.logs) {
      const { client_request_id, ...rest } = logDto;
      const row: Record<string, unknown> = {
        ...rest,
        profile_samples: logDto.profile_samples ?? null,
        user_id: userId,
        synced_at: new Date().toISOString(),
      };

      // Upsert by id: a batch that partially applied and is re-sent updates its
      // own rows instead of failing forever on a 23505 primary-key collision.
      const log = client_request_id
        ? assertNoError(
            await client
              .from('dive_logs')
              .upsert({ ...row, id: client_request_id }, { onConflict: 'id' })
              .select('*')
              .single(),
          )
        : assertNoError(
            await client.from('dive_logs').insert(row).select('*').single(),
          );

      synced.push(log as DiveLog);
    }

    return synced;
  }

  /** A centre confirms a dive that happened on one of its trips. */
  async verify(token: string, logId: string) {
    const client = this.supabase.createClient(token);
    const { data, error } = await client.rpc('verify_dive_log', { p_log_id: logId });
    if (error) throw new BadRequestException(error.message);
    const result = data as { error?: string };
    if (result?.error) throw new BadRequestException(result.error);
    return result;
  }
}
