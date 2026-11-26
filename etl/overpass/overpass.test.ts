import { afterEach, describe, expect, it } from 'vitest';
import {
  buildOperatorQuery,
  buildOverpassQuery,
  countryRegions,
  OVERPASS_REGIONS,
  WORLD_COUNTRY_CODES,
} from '../shared/dive-site-utils';
import { isBusinessPoi, selectedScopes } from './index';

const mediterranean = OVERPASS_REGIONS.find((r) => r.name === 'mediterranean')!;
const italy = countryRegions(['IT'])[0];

describe('business POIs', () => {
  it('rejects dive centres, shops, hotels and sports centres', () => {
    // Names taken from prod rows that were stored as dive sites.
    expect(isBusinessPoi({ amenity: 'dive_centre', name: 'Extra Divers Makadi Bay' })).toBe(true);
    expect(isBusinessPoi({ shop: 'scuba_diving' })).toBe(true);
    expect(isBusinessPoi({ tourism: 'resort' })).toBe(true);
    expect(isBusinessPoi({ leisure: 'sports_centre' })).toBe(true);
  });

  it('keeps a real site that happens to carry a business-ish name', () => {
    expect(isBusinessPoi({ sport: 'scuba_diving', name: 'House Reef' })).toBe(false);
    expect(isBusinessPoi({ historic: 'wreck' })).toBe(false);
  });
});

describe('Overpass query builders', () => {
  it('filters a bounding box scope by its box', () => {
    const query = buildOverpassQuery(mediterranean);
    expect(query).toContain('(30,-6,46,36)');
    expect(query).not.toContain('(area.scope)');
    expect(query).not.toContain('area["ISO3166-1"');
  });
  it('reads the dive-community tags the boxes used to miss', () => {
    const query = buildOverpassQuery(mediterranean);
    expect(query).toContain('["sport:scuba_diving"="yes"]');
  });

  it('filters a country scope by its OSM area, not a box', () => {
    const query = buildOverpassQuery(italy);
    expect(query).toContain('area["ISO3166-1"="IT"][admin_level=2]->.scope;');
    expect(query).toContain('(area.scope)');
    expect(query).not.toContain('(0,0,0,0)');
  });

  it('uses the area form for operators too', () => {
    expect(buildOperatorQuery(italy)).toContain('area["ISO3166-1"="IT"]');
    expect(buildOperatorQuery(mediterranean)).toContain('(30,-6,46,36)');
  });
});

describe('country scope list', () => {
  it('exposes one scope per ISO code', () => {
    const scopes = countryRegions(['IT', 'US']);
    expect(scopes.map((s) => s.iso)).toEqual(['IT', 'US']);
    expect(scopes.every((s) => s.name.startsWith('country_'))).toBe(true);
  });

  it('keeps a sane world code list', () => {
    expect(WORLD_COUNTRY_CODES.every((c) => /^[A-Z]{2}$/.test(c))).toBe(true);
    expect(new Set(WORLD_COUNTRY_CODES).size).toBe(WORLD_COUNTRY_CODES.length);
    expect(WORLD_COUNTRY_CODES.length).toBeGreaterThan(200);
    for (const code of ['IT', 'US', 'AU', 'ZA', 'JP', 'NL', 'AT']) {
      expect(WORLD_COUNTRY_CODES).toContain(code);
    }
  });
});

describe('selectedScopes', () => {
  const originalRegions = process.env.OVERPASS_REGIONS;
  const originalCountries = process.env.OVERPASS_COUNTRIES;

  afterEach(() => {
    process.env.OVERPASS_REGIONS = originalRegions;
    process.env.OVERPASS_COUNTRIES = originalCountries;
  });

  it('sweeps only the ocean boxes by default', () => {
    delete process.env.OVERPASS_COUNTRIES;
    delete process.env.OVERPASS_REGIONS;
    expect(selectedScopes().every((s) => !s.iso)).toBe(true);
    expect(selectedScopes()).toHaveLength(OVERPASS_REGIONS.length);
  });

  it('adds every country on OVERPASS_COUNTRIES=all', () => {
    delete process.env.OVERPASS_REGIONS;
    process.env.OVERPASS_COUNTRIES = 'all';
    expect(selectedScopes()).toHaveLength(OVERPASS_REGIONS.length + WORLD_COUNTRY_CODES.length);
  });

  it('selects a comma list of countries', () => {
    delete process.env.OVERPASS_REGIONS;
    process.env.OVERPASS_COUNTRIES = 'it, us';
    const scopes = selectedScopes();
    expect(scopes).toHaveLength(OVERPASS_REGIONS.length + 2);
    expect(scopes.map((s) => s.iso).filter(Boolean)).toEqual(['IT', 'US']);
  });
});
