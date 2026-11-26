import { describe, expect, it } from 'vitest';
import { planCountryUpdates } from './backfill-operator-country';
import type { AdminPlace } from '../shared/geo-boundaries';

const place = (countryCode: string): AdminPlace => ({ countryCode, country: countryCode, admin1: null });

// Real PostgREST EWKB points: Portofino (IT) and a Florida Keys address (US).
const PORTOFINO = '0101000020E61000000776A15E95742240643F8BA5482C4640';
const FLORIDA = '0101000020E61000006A0602AEF52154C0D310FA3EC1003940';

describe('operator country backfill', () => {
  it('groups ids by the country the point falls in', () => {
    const lookup = (lat: number): AdminPlace => place(lat > 40 ? 'IT' : 'US');
    const { byCountry, skipped } = planCountryUpdates(
      [
        { id: 'a', location: PORTOFINO },
        { id: 'b', location: FLORIDA },
        { id: 'c', location: PORTOFINO },
      ],
      lookup,
    );
    expect(byCountry.get('IT')).toEqual(['a', 'c']);
    expect(byCountry.get('US')).toEqual(['b']);
    expect(skipped).toBe(0);
  });

  it('counts a row it cannot place instead of guessing', () => {
    const { byCountry, skipped } = planCountryUpdates(
      [
        { id: 'a', location: null },
        { id: 'b', location: PORTOFINO },
      ],
      () => place('XX'),
    );
    expect(byCountry.size).toBe(0);
    expect(skipped).toBe(2);
  });
});
