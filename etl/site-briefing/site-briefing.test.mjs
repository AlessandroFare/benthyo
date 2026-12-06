import { describe, expect, it } from 'vitest';

import { briefingFor, isJunkDescription } from './lib.mjs';

const reef = {
  name: 'Bait Reef',
  site_type: 'reef',
  access_type: 'boat',
  depth_min: 5,
  depth_max: 18,
  region: 'Queensland',
  country_code: 'AU',
  description: null,
  metadata: {},
};

describe('isJunkDescription', () => {
  it('treats missing, short and source-label text as junk', () => {
    expect(isJunkDescription(null)).toBe(true);
    expect(isJunkDescription('   ')).toBe(true);
    expect(isJunkDescription('Nice reef.')).toBe(true);
    expect(isJunkDescription('reef in Australia')).toBe(true);
    expect(isJunkDescription('shipwreck off the Scottish coast')).toBe(true);
    expect(isJunkDescription('Popular Mediterranean dive site.')).toBe(true);
    expect(isJunkDescription('n/a')).toBe(true);
  });

  it('keeps a description a person actually wrote', () => {
    expect(
      isJunkDescription(
        'A gentle coral garden on the sheltered side of the island, best at slack high water.',
      ),
    ).toBe(false);
  });
});

describe('briefingFor', () => {
  it('states type, place, depth and access', () => {
    expect(briefingFor(reef)).toBe(
      'Reef dive in Queensland, Australia, 5–18 m deep, boat access.',
    );
  });

  it('marks an estimated depth', () => {
    expect(
      briefingFor({ ...reef, metadata: { depth_estimated: true } }),
    ).toContain('about 5–18 m deep');
    expect(
      briefingFor({
        ...reef,
        depth_min: 0,
        metadata: { depth_estimated: true },
      }),
    ).toContain('down to about 18 m');
  });

  it('says "Dive site", not "Dive dive", for an unclassified site', () => {
    expect(briefingFor({ ...reef, site_type: 'other' })).toBe(
      'Dive site in Queensland, Australia, 5–18 m deep, boat access.',
    );
  });

  it('uses only the country when the region is the country', () => {
    expect(
      briefingFor({ ...reef, region: 'Australia', country_code: 'AU' }),
    ).toContain('in Australia,');
  });

  it('drops a placeholder country code instead of printing XX', () => {
    const text = briefingFor({ ...reef, country_code: 'XX', region: null });
    expect(text).toBe('Reef dive, 5–18 m deep, boat access.');
  });

  it('adds registry facts for a wreck', () => {
    const wreck = {
      ...reef,
      site_type: 'wreck',
      region: null,
      country_code: 'GB',
      metadata: {
        ship_type: 'Steel cargo ship',
        date_sunk: '1912-03-04',
        tonnage: 5000,
      },
    };
    expect(briefingFor(wreck)).toBe(
      'Wreck dive in United Kingdom, 5–18 m deep, boat access. ' +
        'The wreck is recorded as a steel cargo ship, sunk in 1912, 5,000 t.',
    );
  });

  it('returns null when the row has nothing but a type', () => {
    expect(
      briefingFor({
        site_type: 'other',
        access_type: null,
        depth_min: 0,
        depth_max: 0,
        region: null,
        country_code: 'XX',
        metadata: {},
      }),
    ).toBeNull();
  });
});
