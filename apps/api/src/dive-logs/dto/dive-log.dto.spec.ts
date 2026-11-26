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
});
