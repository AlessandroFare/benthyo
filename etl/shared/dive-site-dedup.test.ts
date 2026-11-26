import { describe, expect, it } from 'vitest';
import {
  clusterDuplicateSites,
  compareCanonical,
  haversineMeters,
  isSameSite,
  normalizeSiteName,
  type SiteCandidate,
} from './dive-site-dedup';

let nextId = 0;

function site(overrides: Partial<SiteCandidate> & { name: string }): SiteCandidate {
  return {
    id: `site-${nextId++}`,
    slug: overrides.name.toLowerCase().replace(/\s+/g, '-'),
    country_code: 'EG',
    region: null,
    verified: false,
    user_created: false,
    source: 'opendivemap',
    created_at: '2026-01-01T00:00:00Z',
    sighting_count: 0,
    lat: 27.2,
    lng: 34.4,
    ...overrides,
  };
}

describe('normalizeSiteName', () => {
  it('drops parentheticals, diacritics and noise tokens', () => {
    expect(normalizeSiteName('Blue Hole (Dahab)')).toBe('blue hole');
    expect(normalizeSiteName('SS Thistlegorm Wreck')).toBe('thistlegorm');
    expect(normalizeSiteName('Île de la Tortue')).toBe('ile de la tortue');
    expect(normalizeSiteName('The Dive Site')).toBe('');
  });
});

describe('haversineMeters', () => {
  it('measures one degree of latitude as ~111 km', () => {
    expect(haversineMeters(0, 0, 1, 0)).toBeGreaterThan(110_000);
    expect(haversineMeters(0, 0, 1, 0)).toBeLessThan(112_000);
  });

  it('returns 0 for the same point', () => {
    expect(haversineMeters(27.2, 34.4, 27.2, 34.4)).toBe(0);
  });
});

describe('isSameSite', () => {
  it('matches the same name within the radius across sources', () => {
    const a = site({ name: 'Blue Hole', source: 'opendivemap', lat: 27.2, lng: 34.4 });
    const b = site({ name: 'Blue Hole', source: 'wikidata', lat: 27.2004, lng: 34.4 });
    expect(isSameSite(a, b)).toBe(true);
  });

  it('rejects the same name outside the radius', () => {
    const a = site({ name: 'Blue Hole', lat: 27.2, lng: 34.4 });
    const b = site({ name: 'Blue Hole', source: 'wikidata', lat: 27.21, lng: 34.4 });
    expect(isSameSite(a, b)).toBe(false);
  });

  it('never merges two rows from the same source', () => {
    const a = site({ name: 'Blue Hole' });
    const b = site({ name: 'Blue Hole', lat: 27.2001 });
    expect(isSameSite(a, b)).toBe(false);
  });

  it('never merges two user-created sites', () => {
    const a = site({ name: 'Blue Hole', user_created: true });
    const b = site({ name: 'Blue Hole', user_created: true, source: 'wikidata' });
    expect(isSameSite(a, b)).toBe(false);
  });

  it('matches a two-token name contained in a longer one', () => {
    const a = site({ name: 'Blue Hole', lat: 27.2, lng: 34.4 });
    const b = site({ name: 'Blue Hole Dahab', source: 'wikivoyage', lat: 27.2005 });
    expect(isSameSite(a, b)).toBe(true);
  });

  it('rejects a single-token name contained in a longer one', () => {
    const a = site({ name: 'Coral', lat: 27.2, lng: 34.4 });
    const b = site({ name: 'Coral Garden', source: 'wikivoyage', lat: 27.2005 });
    expect(isSameSite(a, b)).toBe(false);
  });

  it('rejects different countries', () => {
    const a = site({ name: 'Blue Hole', country_code: 'EG' });
    const b = site({ name: 'Blue Hole', source: 'wikidata', country_code: 'IT' });
    expect(isSameSite(a, b)).toBe(false);
  });

  it('treats an unknown country as compatible', () => {
    const a = site({ name: 'Blue Hole', country_code: 'XX' });
    const b = site({ name: 'Blue Hole', source: 'wikidata', country_code: 'EG' });
    expect(isSameSite(a, b)).toBe(true);
  });

  it('rejects names with nothing identifying left', () => {
    const a = site({ name: 'The Wreck' });
    const b = site({ name: 'The Wreck', source: 'wikidata' });
    expect(isSameSite(a, b)).toBe(false);
  });
});

describe('compareCanonical', () => {
  it('prefers user-created, then verified, then curated source', () => {
    const userSite = site({ name: 'A', user_created: true, source: 'apify_google_maps' });
    const verified = site({ name: 'B', verified: true, source: 'overpass' });
    const curated = site({ name: 'C', source: 'wikivoyage' });
    const sorted = [curated, verified, userSite].sort(compareCanonical);
    expect(sorted.map((s) => s.name)).toEqual(['A', 'B', 'C']);
  });

  it('prefers the row with more sightings, then the older one', () => {
    const busy = site({ name: 'busy', source: 'overpass', sighting_count: 9 });
    const quiet = site({ name: 'quiet', source: 'overpass', sighting_count: 1 });
    expect([quiet, busy].sort(compareCanonical)[0].name).toBe('busy');

    const older = site({ name: 'older', source: 'overpass', created_at: '2025-01-01T00:00:00Z' });
    const newer = site({ name: 'newer', source: 'overpass', created_at: '2026-01-01T00:00:00Z' });
    expect([newer, older].sort(compareCanonical)[0].name).toBe('older');
  });
});

describe('clusterDuplicateSites', () => {
  it('groups one physical site across sources with the canonical first', () => {
    const sites = [
      site({ name: 'Blue Hole', source: 'opendivemap', lat: 27.2, lng: 34.4 }),
      site({ name: 'Blue Hole', source: 'wikidata', lat: 27.2004, lng: 34.4 }),
      site({ name: 'Blue Hole (Dahab)', source: 'wikivoyage', lat: 27.2006, lng: 34.4002 }),
      site({ name: 'Ras Mohammed', source: 'overpass', lat: 27.73, lng: 34.25 }),
    ];
    const clusters = clusterDuplicateSites(sites);
    expect(clusters).toHaveLength(1);
    expect(clusters[0].map((s) => s.source)).toEqual([
      'wikivoyage',
      'wikidata',
      'opendivemap',
    ]);
  });

  it('keeps unrelated sites apart', () => {
    const sites = [
      site({ name: 'Blue Hole', lat: 27.2, lng: 34.4 }),
      site({ name: 'Coral Garden', source: 'wikidata', lat: 27.3, lng: 34.5 }),
    ];
    expect(clusterDuplicateSites(sites)).toHaveLength(0);
  });

  it('chains transitive matches into one cluster', () => {
    const sites = [
      site({ name: 'Blue Hole', source: 'opendivemap', lat: 27.2, lng: 34.4 }),
      site({ name: 'Blue Hole', source: 'wikidata', lat: 27.2008, lng: 34.4 }),
      site({ name: 'Blue Hole', source: 'overpass', lat: 27.2016, lng: 34.4 }),
    ];
    expect(clusterDuplicateSites(sites)).toHaveLength(1);
    expect(clusterDuplicateSites(sites)[0]).toHaveLength(3);
  });
});
