import { Injectable } from '@nestjs/common';
import { createHash } from 'node:crypto';
import { SupabaseService } from '../database/supabase.service';
import { assertNoError } from '../common/utils/supabase-error.util';
import { CreateDiveLogDto } from '../dive-logs/dto/dive-log.dto';
import { DiveLogsService } from '../dive-logs/dive-logs.service';
import { BleImportDto, RegisterBleDeviceDto } from './dto/ble-sync.dto';

/** Mean of the sampled depth profile, or null. Never a guess (ADR-020). */
function measuredAvgDepth(samples?: { depth_m: number }[]): number | null {
  const depths = (samples ?? []).map((s) => Number(s?.depth_m)).filter((d) => Number.isFinite(d));
  if (!depths.length) return null;
  return Math.round((depths.reduce((a, d) => a + d, 0) / depths.length) * 10) / 10;
}

@Injectable()
export class BleSyncService {
  constructor(
    private readonly supabase: SupabaseService,
    private readonly diveLogs: DiveLogsService,
  ) {}

  async listDevices(token: string, userId: string) {
    const client = this.supabase.createClient(token);
    return assertNoError(
      await client
        .from('dive_computer_devices')
        .select('*')
        .eq('user_id', userId)
        .order('last_sync_at', { ascending: false, nullsFirst: false }),
    );
  }

  async registerDevice(token: string, userId: string, dto: RegisterBleDeviceDto) {
    const client = this.supabase.createClient(token);
    return assertNoError(
      await client
        .from('dive_computer_devices')
        .upsert(
          {
            user_id: userId,
            device_name: dto.device_name,
            device_uuid: dto.device_uuid,
            manufacturer: dto.manufacturer ?? null,
            model: dto.model ?? null,
          },
          { onConflict: 'user_id,device_uuid' },
        )
        .select('*')
        .single(),
    );
  }

  async importDives(token: string, userId: string, dto: BleImportDto) {
    const client = this.supabase.createClient(token);
    const device = assertNoError(
      await client
        .from('dive_computer_devices')
        .select('id, device_name')
        .eq('user_id', userId)
        .eq('device_uuid', dto.device_uuid)
        .maybeSingle(),
    );

    const deviceLabel = device?.device_name ?? dto.device_uuid;
    const created: unknown[] = [];
    const errors: string[] = [];
    let skipped = 0;

    for (const dive of dto.dives) {
      // A sync re-reads every dive the computer holds, so the same dive comes
      // back on each run. The fingerprint (device + date + duration + depth)
      // makes the insert collide on the unique index from migration 109
      // instead of duplicating the logbook.
      const fingerprint = createHash('sha256')
        .update([dto.device_uuid, dive.dive_date, dive.duration_min, dive.max_depth_m].join('|'))
        .digest('hex')
        .slice(0, 32);

      const logDto: CreateDiveLogDto = {
        dive_date: dive.dive_date,
        max_depth_m: dive.max_depth_m,
        avg_depth_m: measuredAvgDepth(dive.profile_samples) ?? undefined,
        duration_min: dive.duration_min,
        notes: `Imported via BLE from ${deviceLabel}`,
        profile_samples: dive.profile_samples,
        import_source: 'ble',
        import_fingerprint: fingerprint,
      };

      try {
        created.push(await this.diveLogs.create(token, userId, logDto));
      } catch (e) {
        const message = e instanceof Error ? e.message : String(e);
        skipped += 1;
        // 23505 (duplicate fingerprint) is the normal "already imported" case;
        // anything else is a real failure the caller must see, not swallow.
        if (!message.includes('23505') && !/duplicate key/i.test(message)) {
          errors.push(message.slice(0, 200));
        }
      }
    }

    if (device) {
      await client
        .from('dive_computer_devices')
        .update({ last_sync_at: new Date().toISOString() })
        .eq('id', device.id);
    }

    return { imported: created.length, skipped, errors, logs: created };
  }
}
