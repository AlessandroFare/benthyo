import type { NestApplicationOptions } from '@nestjs/common';

/**
 * `rawBody` makes Nest keep the untouched request bytes on `req.rawBody`.
 * The Stripe webhook verifies the signature over those exact bytes, so
 * without it Nest hands the handler the parsed JSON and every event is
 * rejected with a signature error.
 */
export const APP_OPTIONS: NestApplicationOptions = { rawBody: true };
