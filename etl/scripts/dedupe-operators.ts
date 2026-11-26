import '../shared/env';
import { logger, logJobSummary } from '../shared/logger';
import { getSupabase } from '../shared/supabase';
import { decodeEwkbPoint } from '../shared/site-dedupe';
import { isMainModule } from '../shared/cli';

/**
 * Collapse the same dive business mapped twice (OSM node + way, or OSM + the
 * Google Maps crawl). The operator importers key by slug, so both rows survive.
 *
 * Conservative on purpose: same normalised name, same country, within 100 m.
 * Anything further apart is two different businesses (chains, generic names).
 * The keeper is the row with the most contact detail; the others' empty fields
 * are copied onto it before they are soft-deleted.
 *
 * Dry run by default; `--apply` writes.
 */

export interface OperatorCandidate {
  id: string;
  name: string;
  country_code: string | null;
  lat: number;
  lng: number;
  website: string | null;
  email: string | null;
  phone: string | null;
  address: string | null;
  description: string | null;
  source: string | null;
  created_at: string;
  metadata: Record<string, unknown> | null;
}

export interface OperatorMergePlan {
  keep: OperatorCandidate;
  drop: OperatorCandidate[];
  /** Fields to copy from a dropped row because the keeper's own value is empty. */
  patch: Partial<Pick<OperatorCandidate, 'website' | 'email' | 'phone' | 'address' | 'description' | 'metadata'>>;
}

const FILL_FIELDS = ['website', 'email', 'phone', 'address', 'description'] as const;

export function normalizeOperatorName(name: string): string {
  return name
    .toLowerCase()
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .replace(/[^a-z0-9]+/g, ' ')
    .trim();
}

function haversineMeters(a: { lat: number; lng: number }, b: { lat: number; lng: number }): number {
  const earthRadius = 6_371_000;
  const toRad = (deg: number) => (deg * Math.PI) / 180;
  const dLat = toRad(b.lat - a.lat);
  const dLng = toRad(b.lng - a.lng);
  const h =
    Math.sin(dLat / 2) ** 2 +
    Math.cos(toRad(a.lat)) * Math.cos(toRad(b.lat)) * Math.sin(dLng / 2) ** 2;
  return 2 * earthRadius * Math.asin(Math.sqrt(h));
}

const filled = (value: string | null | undefined): value is string =>
  value != null && value !== '';

export function planOperatorMerges(
  rows: OperatorCandidate[],
  radiusMeters = 100,
): OperatorMergePlan[] {
  const groups = new Map<string, OperatorCandidate[]>();
  for (const row of rows) {
    const key = `${normalizeOperatorName(row.name)}|${row.country_code ?? ''}`;
    const list = groups.get(key);
    if (list) list.push(row);
    else groups.set(key, [row]);
  }

  const plans: OperatorMergePlan[] = [];
  for (const group of groups.values()) {
    if (group.length < 2) continue;
    let spread = 0;
    for (let i = 0; i < group.length; i++) {
      for (let j = i + 1; j < group.length; j++) {
        spread = Math.max(spread, haversineMeters(group[i], group[j]));
      }
    }
    if (spread > radiusMeters) continue;

    const contactScore = (row: OperatorCandidate) => FILL_FIELDS.filter((f) => filled(row[f])).length;
    const ranked = [...group].sort(
      (a, b) =>
        contactScore(b) - contactScore(a) ||
        (a.source === 'openstreetmap' ? -1 : 0) - (b.source === 'openstreetmap' ? -1 : 0) ||
        a.created_at.localeCompare(b.created_at),
    );
    const keep = ranked[0];
    const drop = ranked.slice(1);

    const patch: OperatorMergePlan['patch'] = {};
    for (const field of FILL_FIELDS) {
      if (filled(keep[field])) continue;
      const donor = ranked.find((row) => filled(row[field]));
      if (donor) patch[field] = donor[field];
    }
    const googleMapsUrl = ranked.map((row) => row.metadata?.google_maps_url).find(Boolean);
    if (googleMapsUrl && !keep.metadata?.google_maps_url) {
      patch.metadata = { ...(keep.metadata ?? {}), google_maps_url: googleMapsUrl };
    }

    plans.push({ keep, drop, patch });
  }
  return plans;
}

async function fetchOperators(): Promise<OperatorCandidate[]> {
  const supabase = getSupabase();
  const rows: OperatorCandidate[] = [];
  for (let from = 0; ; from += 1000) {
    const { data, error } = await supabase
      .from('operators')
      .select('id,name,country_code,location,website,email,phone,address,description,created_at,metadata')
      .is('deleted_at', null)
      .order('id')
      .range(from, from + 999);
    if (error) throw new Error(error.message);
    if (!data?.length) break;
    for (const raw of data as Array<Record<string, unknown>>) {
      if (!raw.location) continue;
      const point = decodeEwkbPoint(String(raw.location));
      if (!point) continue;
      const metadata = (raw.metadata as Record<string, unknown> | null) ?? null;
      rows.push({
        id: String(raw.id),
        name: String(raw.name),
        country_code: (raw.country_code as string | null) ?? null,
        lat: point.lat,
        lng: point.lng,
        website: (raw.website as string | null) ?? null,
        email: (raw.email as string | null) ?? null,
        phone: (raw.phone as string | null) ?? null,
        address: (raw.address as string | null) ?? null,
        description: (raw.description as string | null) ?? null,
        source: (metadata?.source as string | undefined) ?? null,
        created_at: String(raw.created_at),
        metadata,
      });
    }
    if (data.length < 1000) break;
  }
  return rows;
}

export interface OperatorDedupeOptions {
  apply?: boolean;
  radiusMeters?: number;
}

export async function runOperatorDedupeEtl(
  opts: OperatorDedupeOptions = {},
): Promise<{ groups: number; merged: number }> {
  const supabase = getSupabase();
  const rows = await fetchOperators();
  const plans = planOperatorMerges(rows, opts.radiusMeters ?? 100);
  const merged = plans.reduce((sum, plan) => sum + plan.drop.length, 0);

  logger.info(`operator dedup: ${plans.length} group(s), ${merged} duplicate(s)`);
  if (!opts.apply) {
    for (const plan of plans) {
      logger.info(`  keep "${plan.keep.name}" (${plan.keep.source}), drop ${plan.drop.length}`);
    }
  } else {
    const now = new Date().toISOString();
    for (const plan of plans) {
      if (Object.keys(plan.patch).length > 0) {
        const { error } = await supabase
          .from('operators')
          .update({ ...plan.patch, updated_at: now })
          .eq('id', plan.keep.id);
        if (error) throw new Error(`${plan.keep.name}: ${error.message}`);
      }
      const { error } = await supabase
        .from('operators')
        .update({
          deleted_at: now,
          delete_reason: `duplicate operator of ${plan.keep.name} (merged)`,
        })
        .in('id', plan.drop.map((row) => row.id));
      if (error) throw new Error(`${plan.keep.name}: ${error.message}`);
    }
  }

  logJobSummary('dedupe-operators', { processed: rows.length, upserted: merged, skipped: 0, errors: [] });
  return { groups: plans.length, merged };
}

if (isMainModule(import.meta.url)) {
  runOperatorDedupeEtl({ apply: process.argv.includes('--apply') }).catch((err) => {
    logger.error('operator dedup failed', { error: err instanceof Error ? err.message : String(err) });
    process.exit(1);
  });
}