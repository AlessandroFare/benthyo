/**
 * ETL environment loader — the single place dotenv is configured.
 *
 * The repo root `.env` (../.env relative to etl/) is the source of truth.
 * `etl/.env` is an optional local fallback that only fills keys the root does
 * not define (e.g. a local Supabase URL). dotenv keeps the FIRST value it
 * sees, so loading the root first makes it win on any overlapping key.
 *
 * Import this instead of 'dotenv/config' so every entry point behaves the same
 * and a direct `pnpm <script>` from etl/ still targets the root config.
 */
import { config } from 'dotenv';

config({ path: ['../.env', '.env'] });
