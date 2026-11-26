import { describe, expect, it } from 'vitest';
import { decodeEwkbPoint, normalizeSiteName } from '../shared/site-dedupe';
import { decodeScubaspotSites, type ScubaspotPayload } from './index';

// First three rows of the real /api/map/sites payload.
const payload: ScubaspotPayload = {
  v: 2,
  i: ['179401425', '255700437', '973641312'],
  n: ['Matagi', 'Lighthouse', 'West Reef'],
  x: [-1797542, 8089, 15160],
  y: [-167224, -742, 450072],
  r: [null, 5, null],
  c: [0, 0, 0],
};

describe('scubaspot map payload', () => {
  const close = (site: { lat: number; lng: number } | undefined, lat: number, lng: number) => {
    expect(site).toBeDefined();
    expect(site!.lat).toBeCloseTo(lat, 4);
    expect(site!.lng).toBeCloseTo(lng, 4);
  };

  it('undoes the delta encoding to real coordinates', () => {
    const sites = decodeScubaspotSites(payload);
    expect(sites).toHaveLength(3);
    expect(sites[0].name).toBe('Matagi');
    close(sites[0], -16.7224, -179.7542);
    expect(sites[1].name).toBe('Lighthouse');
    close(sites[1], -16.7966, -178.9453);
    expect(sites[2].name).toBe('West Reef');
    close(sites[2], 28.2106, -177.4293);
  });

  it('keeps accumulating when a row is dropped', () => {
    const sites = decodeScubaspotSites({
      ...payload,
      n: ['', 'Lighthouse', 'West Reef'],
    });
    expect(sites.map((s) => s.name)).toEqual(['Lighthouse', 'West Reef']);
    close(sites[1], 28.2106, -177.4293);
  });

  it('normalises names for duplicate matching', () => {
    expect(normalizeSiteName("Île d'If")).toBe('ile d if');
    expect(normalizeSiteName('The  OLD Wreck!')).toBe('the old wreck');
  });
});

describe('EWKB point', () => {
  it('reads a PostGIS geography point', () => {
    // Real prod value for a site at 26.99 N, 33.91 E.
    const pt = decodeEwkbPoint('0101000020E61000005B913DE713F44040AA2FA6F4A7FC3A40');
    expect(pt).not.toBeNull();
    expect(pt!.lng).toBeCloseTo(33.9068574, 6);
    expect(pt!.lat).toBeCloseTo(26.9869378, 6);
  });

  it('returns null on garbage', () => {
    expect(decodeEwkbPoint('00')).toBeNull();
  });
});
