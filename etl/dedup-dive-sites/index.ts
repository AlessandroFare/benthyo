import '../shared/env';
import { getSupabase } from '../shared/supabase';
import { logger, logJobSummary } from '../shared/logger';
import { isMainModule } from '../shared/cli';
import {
  clusterDuplicateSites,
  haversineMeters,
  type SiteCandidate,
} from '../shared/dive-site-dedup';

/**
 * Find dive sites that the same physical place produced in several sources.
 *
 * Dry run by default: it only reports clusters. Pass --apply to merge them
 * through merge_dive_sites(), which re-links every child row and deletes the
 * duplicate in one transaction.
 */

export interface DiveSiteDedupOptions {
  apply?: boolean;
  radiusMeters?: number;
  /** Stop after this many clusters; useful for a first cautious pass. */
  maxClusters?: number;
}

export interface DiveSiteDedupResult {
  sitesScanned: number;
  clusters: number;
  merged: number;
  errors: string[];
}

export async function runDiveSiteDedupEtl(
  opts: DiveSiteDedupOptions = {},
): Promise<DiveSiteDedupResult> {
  const supabase = getSupabase();

  // PostgREST caps one response at db-max-rows (1000 by default), so walk the
  // whole table instead of silently matching only the first page.
  const pageSize = 1000;
  const sites: SiteCandidate[] = [];
  for (let offset = 0; ; offset += pageSize) {
    const { data, error } = await supabase.rpc('dive_site_merge_candidates', {
      p_limit: pageSize,
      p_offset: offset,
    });
    if (error) {
      throw new Error(`dive_site_merge_candidates failed: ${error.message}`);
    }
    const page = (data ?? []) as SiteCandidate[];
    sites.push(...page);
    if (page.length < pageSize) break;
  }
  logger.info(`Loaded ${sites.length} dive sites`);

  const clusters = clusterDuplicateSites(sites, { radiusMeters: opts.radiusMeters });
  const selected = opts.maxClusters ? clusters.slice(0, opts.maxClusters) : clusters;

  let duplicates = 0;
  for (const cluster of selected) {
    const [canonical, ...rest] = cluster;
    duplicates += rest.length;
    logger.info(
      `Cluster: keep "${canonical.name}" (${canonical.slug}, ${canonical.source || 'no source'})`,
    );
    for (const duplicate of rest) {
      const distance = haversineMeters(
        canonical.lat,
        canonical.lng,
        duplicate.lat,
        duplicate.lng,
      );
      logger.info(
        `  drop "${duplicate.name}" (${duplicate.slug}, ${duplicate.source || 'no source'}, ${Math.round(distance)} m)`,
      );
    }
  }

  const result: DiveSiteDedupResult = {
    sitesScanned: sites.length,
    clusters: selected.length,
    merged: 0,
    errors: [],
  };

  if (!opts.apply) {
    logger.info(
      `Dry run: ${selected.length} cluster(s), ${duplicates} duplicate(s). Re-run with --apply to merge.`,
    );
    return result;
  }

  for (const cluster of selected) {
    const [canonical, ...rest] = cluster;
    for (const duplicate of rest) {
      const { error: mergeError } = await supabase.rpc('merge_dive_sites', {
        p_canonical: canonical.id,
        p_duplicate: duplicate.id,
      });
      if (mergeError) {
        result.errors.push(`${duplicate.slug}: ${mergeError.message}`);
        logger.error(`Merge failed for ${duplicate.slug}: ${mergeError.message}`);
        continue;
      }
      result.merged += 1;
      logger.info(`Merged "${duplicate.name}" into "${canonical.name}"`);
    }
  }

  logJobSummary('dedup-dive-sites', {
    processed: sites.length,
    upserted: result.merged,
    skipped: duplicates - result.merged,
    errors: result.errors,
  });
  return result;
}

function parseArgs(argv: string[]): DiveSiteDedupOptions {
  const opts: DiveSiteDedupOptions = { apply: argv.includes('--apply') };
  const readNumber = (prefix: string): number | undefined => {
    const arg = argv.find((a) => a.startsWith(prefix));
    if (!arg) return undefined;
    const value = Number(arg.slice(prefix.length));
    return Number.isFinite(value) && value > 0 ? value : undefined;
  };
  opts.radiusMeters = readNumber('--radius=');
  opts.maxClusters = readNumber('--max-clusters=');
  return opts;
}

if (isMainModule(import.meta.url)) {
  runDiveSiteDedupEtl(parseArgs(process.argv.slice(2))).catch((err) => {
    logger.error('Dive-site dedup failed', {
      error: err instanceof Error ? err.message : String(err),
    });
    process.exit(1);
  });
}
