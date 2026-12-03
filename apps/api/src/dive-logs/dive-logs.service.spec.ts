import { DiveLogsService } from './dive-logs.service';
import { SupabaseService } from '../database/supabase.service';
import { CreateDiveLogDto, UpdateDiveLogDto } from './dto/dive-log.dto';

describe('DiveLogsService offline sync', () => {
  let service: DiveLogsService;
  let supabase: jest.Mocked<Pick<SupabaseService, 'createClient'>>;

  const clientId = '11111111-1111-4111-8111-111111111111';

  const baseDto = {
    client_request_id: clientId,
    dive_date: '2026-11-11',
    max_depth_m: 20,
    duration_min: 40,
  } as CreateDiveLogDto;

  beforeEach(() => {
    supabase = { createClient: jest.fn() };
    service = new DiveLogsService(supabase as unknown as SupabaseService);
  });

  it('uses client_request_id as the row id and does not insert it', async () => {
    const upsert = jest.fn().mockReturnThis();
    const builder = {
      upsert,
      select: jest.fn().mockReturnThis(),
      single: jest.fn().mockResolvedValue({ data: { id: clientId }, error: null }),
    };
    supabase.createClient.mockReturnValue({
      from: jest.fn().mockReturnValue(builder),
    } as never);

    await service.create('token', 'user-1', baseDto);

    expect(upsert).toHaveBeenCalledWith(
      expect.objectContaining({ id: clientId, user_id: 'user-1' }),
      { onConflict: 'id' },
    );
    expect(upsert.mock.calls[0][0]).not.toHaveProperty('client_request_id');
  });

  it('does not write client_request_id on update', async () => {
    const update = jest.fn().mockReturnThis();
    const builder = {
      update,
      eq: jest.fn().mockReturnThis(),
      select: jest.fn().mockReturnThis(),
      single: jest.fn().mockResolvedValue({ data: { id: 'log-1' }, error: null }),
    };
    supabase.createClient.mockReturnValue({
      from: jest.fn().mockReturnValue(builder),
    } as never);

    const patch = {
      client_request_id: clientId,
      notes: 'edited',
    } as UpdateDiveLogDto;
    await service.update('token', 'user-1', 'log-1', patch);

    expect(update.mock.calls[0][0]).not.toHaveProperty('client_request_id');
    expect(update.mock.calls[0][0]).toMatchObject({ notes: 'edited' });
  });
});
