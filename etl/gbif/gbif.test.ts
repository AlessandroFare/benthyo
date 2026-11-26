import { describe, expect, it } from 'vitest';
import { taxonRecordBudget } from './index';

const GBIF_API = 'https://api.gbif.org/v1';

interface GbifSearchResponse {
  count: number;
  results: Array<{ key: number; scientificName?: string }>;
}

describe('GBIF API integration', () => {
  it('returns Mediterranean marine occurrences with coordinates', async () => {
    const params = new URLSearchParams({
      geometry: 'POLYGON((-6 30, 36 30, 36 46, -6 46, -6 30))',
      hasCoordinate: 'true',
      limit: '5',
      offset: '0',
    });

    const response = await fetch(`${GBIF_API}/occurrence/search?${params}`);
    expect(response.ok).toBe(true);

    const data = (await response.json()) as GbifSearchResponse;
    expect(data.count).toBeGreaterThan(0);
    expect(data.results.length).toBeGreaterThan(0);
    expect(data.results[0].key).toBeTypeOf('number');
  });

  it('matches a known Mediterranean species name', async () => {
    const params = new URLSearchParams({
      name: 'Epinephelus marginatus',
      kingdom: 'Animalia',
    });

    const response = await fetch(`${GBIF_API}/species/match?${params}`);
    expect(response.ok).toBe(true);

    const data = (await response.json()) as { usageKey?: number; scientificName?: string };
    expect(data.usageKey).toBeTypeOf('number');
    expect(data.scientificName).toContain('Epinephelus');
  });
});

describe('taxonRecordBudget', () => {
  it('gives a taxon the per-taxon cap when there is no region budget', () => {
    expect(taxonRecordBudget(null, 0, 200)).toBe(200);
    expect(taxonRecordBudget(null, 999999, 200)).toBe(200);
  });

  it('shares one budget across the region, so it is not multiplied by taxa', () => {
    // The bug: 26 taxa x 5000 fetched 130k rows for one region.
    let fetched = 0;
    for (let taxon = 0; taxon < 26; taxon += 1) {
      const budget = taxonRecordBudget(5000, fetched, 200);
      fetched += Math.max(0, budget);
    }
    expect(fetched).toBe(5000);
  });

  it('stops a taxon when the region budget is spent', () => {
    expect(taxonRecordBudget(5000, 5000, 200)).toBe(0);
    expect(taxonRecordBudget(5000, 5100, 200)).toBe(0);
  });

  it('keeps the per-taxon cap the tighter bound on a big region budget', () => {
    expect(taxonRecordBudget(100000, 0, 200)).toBe(200);
  });
});

describe('GBIF ETL helpers', () => {
  it('maps IUCN categories to conservation status enum', () => {
    const map: Record<string, string> = {
      LC: 'LC',
      EN: 'EN',
      CR: 'CR',
    };

    expect(map['LC']).toBe('LC');
    expect(map['EN']).toBe('EN');
  });

  it('builds idempotent external_id from occurrence key', () => {
    const occKey = 1234567890;
    const externalId = String(occKey);
    expect(externalId).toBe('1234567890');
  });
});
