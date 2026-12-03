import { plainToInstance } from 'class-transformer';
import { validate } from 'class-validator';
import { CreateDiveLogDto } from './dive-log.dto';

describe('CreateDiveLogDto offline payload', () => {
  it('accepts the sanitized mobile queue payload', async () => {
    const dto = plainToInstance(CreateDiveLogDto, {
      client_request_id: '11111111-1111-4111-8111-111111111111',
      dive_site_id: null,
      operator_id: null,
      dive_date: '2026-11-11',
      dive_number: null,
      dive_type: 'snorkel',
      max_depth_m: 4,
      avg_depth_m: 14,
      duration_min: 40,
      water_temp_surface_c: null,
      water_temp_bottom_c: null,
      visibility_m: null,
      current_strength: null,
      tank_start_bar: null,
      tank_end_bar: null,
      tank_size_l: null,
      gas_mix: 'air',
      buddy_name: null,
      notes: null,
      rating: null,
    });

    const errors = await validate(dto, {
      whitelist: true,
      forbidNonWhitelisted: true,
    });

    expect(errors).toEqual([]);
  });

  it('rejects an unknown dive type', async () => {
    const dto = plainToInstance(CreateDiveLogDto, {
      dive_date: '2026-11-11',
      dive_type: 'submarine',
      max_depth_m: 4,
      duration_min: 40,
    });

    const errors = await validate(dto, { whitelist: true });
    expect(errors.map((e) => e.property)).toContain('dive_type');
  });

  it('accepts the PADI condition and gas fields', async () => {
    const dto = plainToInstance(CreateDiveLogDto, {
      dive_date: '2026-11-27',
      max_depth_m: 18,
      duration_min: 45,
      water_entry: 'boat',
      water_type: 'salt',
      body_of_water: 'ocean',
      surge_strength: 'moderate',
      weight_feel: 'good',
      cylinder_material: 'steel',
      o2_pct: 32,
      n2_pct: 68,
      he_pct: null,
      gas_mix: 'nitrox40',
    });

    const errors = await validate(dto, {
      whitelist: true,
      forbidNonWhitelisted: true,
    });
    expect(errors).toEqual([]);
  });

  it('rejects an unknown body of water', async () => {
    const dto = plainToInstance(CreateDiveLogDto, {
      dive_date: '2026-11-27',
      max_depth_m: 18,
      duration_min: 45,
      body_of_water: 'swimming_pool',
    });

    const errors = await validate(dto, { whitelist: true });
    expect(errors.map((e) => e.property)).toContain('body_of_water');
  });

  it('accepts a training log with its course', async () => {
    const dto = plainToInstance(CreateDiveLogDto, {
      dive_date: '2026-11-27',
      max_depth_m: 12,
      duration_min: 40,
      log_kind: 'training',
      training_course_id: '11111111-1111-4111-8111-111111111111',
    });

    const errors = await validate(dto, {
      whitelist: true,
      forbidNonWhitelisted: true,
    });
    expect(errors).toEqual([]);
  });

  it('rejects an unknown log kind', async () => {
    const dto = plainToInstance(CreateDiveLogDto, {
      dive_date: '2026-11-27',
      max_depth_m: 12,
      duration_min: 40,
      log_kind: 'draft',
    });

    const errors = await validate(dto, { whitelist: true });
    expect(errors.map((e) => e.property)).toContain('log_kind');
  });

  it('accepts the full offline queue payload (GPS, gear, import fields)', async () => {
    // Regression: the mobile queue sends these seven fields on every offline
    // write (dive_logs_providers.dart toPayload), but the DTO did not declare
    // them, so forbidNonWhitelisted returned 400 and the item burned its five
    // retries into the dead-letter queue instead of syncing.
    const dto = plainToInstance(CreateDiveLogDto, {
      dive_site_id: '22222222-2222-4222-8222-222222222222',
      operator_id: null,
      dive_date: '2026-12-03',
      dive_type: 'scuba',
      entry_time: '2026-12-03T09:00:00.000Z',
      exit_time: '2026-12-03T09:45:00.000Z',
      entry_lat: 38.1157,
      entry_lng: 13.3615,
      exit_lat: null,
      exit_lng: null,
      max_depth_m: 18.4,
      avg_depth_m: 12.1,
      duration_min: 45,
      gear_item_ids: ['33333333-3333-4333-8333-333333333333'],
      gas_mix: 'air',
      import_fingerprint: 'a1b2c3d4e5f6a7b8c9d0e1f2a3b4c5d6',
      import_source: 'ble',
      profile_samples: [
        { t_sec: 0, depth_m: 0 },
        { t_sec: 60, depth_m: 18.4 },
      ],
    });

    const errors = await validate(dto, {
      whitelist: true,
      forbidNonWhitelisted: true,
    });
    expect(errors).toEqual([]);
  });
});
