import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  InternalServerErrorException,
  Logger,
  NotFoundException,
} from '@nestjs/common';
import { PostgrestError } from '@supabase/supabase-js';

const logger = new Logger('SupabaseError');

/**
 * Map a Supabase/Postgrest error to the right HTTP exception. This is
 * the single place where the PostgREST error vocabulary is translated
 * into Nest exceptions.
 *
 * The messages that go to the client name no table, column or
 * constraint: PostgREST's own wording leaks the schema ("null value in
 * column max_depth_m violates not-null constraint", constraint names on
 * 409). The raw message is logged instead.
 */
export function mapSupabaseError(error: PostgrestError): never {
  const message = error?.message ?? 'Database error';
  const code = error?.code ?? '';
  logger.warn(`PostgREST ${code || '-'}: ${message}`);

  if (code === 'PGRST116' || message.includes('0 rows')) {
    throw new NotFoundException('Not found');
  }
  if (code === '23505') {
    throw new ConflictException('That record already exists');
  }
  if (code === '42501' || code === 'PGRST301') {
    throw new ForbiddenException('You do not have access to this resource');
  }
  if (code === '23502') {
    throw new BadRequestException('A required field is missing');
  }
  if (code === '23514') {
    throw new BadRequestException('A value is outside the allowed range');
  }
  if (code.startsWith('22')) {
    throw new BadRequestException('One of the values has the wrong format');
  }
  if (code.startsWith('23')) {
    throw new BadRequestException('The request conflicts with existing data');
  }

  throw new InternalServerErrorException('Internal server error');
}

/**
 * Check that the result has no error and return the data payload.
 * Generic over the shape of the data field so it can be used with
 * `.select(...)`, `.rpc(...)`, `.update(...)`, etc.
 */
export function assertNoError<T>(result: { data: T; error: PostgrestError | null }): T {
  if (result.error) {
    mapSupabaseError(result.error);
  }
  return result.data as T;
}

/**
 * Convenience: when the result has a `count` field too (e.g. after a
 * `.select('*', { count: 'exact' })`).
 */
export function assertNoErrorWithCount<T>(result: {
  data: T;
  error: PostgrestError | null;
  count: number | null;
}): T {
  if (result.error) {
    mapSupabaseError(result.error);
  }
  return result.data as T;
}
