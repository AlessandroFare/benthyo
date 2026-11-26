import { plainToInstance } from 'class-transformer';
import { validate } from 'class-validator';
import { CreateSightingDto } from './sighting.dto';

describe('CreateSightingDto offline payload', () => {
  it('accepts the sanitized mobile queue payload', async () => {
    const dto = plainToInstance(CreateSightingDto, {
      client_request_id: '22222222-2222-4222-8222-222222222222',
      dive_site_id: '33333333-3333-4333-8333-333333333333',
      species_id: '44444444-4444-4444-8444-444444444444',
      dive_log_id: null,
      observed_at: '2026-11-11T10:00:00.000',
      depth_m: 12,
      count: 1,
      confidence_level: 'likely',
      notes: null,
      behavior_tags: [],
      photo_urls: [],
    });

    const errors = await validate(dto, {
      whitelist: true,
      forbidNonWhitelisted: true,
    });

    expect(errors).toEqual([]);
  });
});
