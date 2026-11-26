import { describe, expect, it } from 'vitest';
import { resolveCountryCode } from './index';
import type { AdminPlace } from '../shared/geo-boundaries';

/** Stub lookup: everything is Italy unless the test says otherwise. */
const lookup = (code: string): ((lat: number, lng: number) => AdminPlace) => () => ({
  countryCode: code,
  country: code,
  admin1: null,
});

describe('osm operator country', () => {
  it('prefers the area scope ISO, then a real two-letter tag', () => {
    expect(resolveCountryCode('FR', 'ES', 0, 0, lookup('IT'))).toBe('FR');
    expect(resolveCountryCode(undefined, 'es', 0, 0, lookup('IT'))).toBe('ES');
  });

  it('falls back to the point country when there is no scope or useful tag', () => {
    expect(resolveCountryCode(undefined, undefined, 43.7, 7.3, lookup('IT'))).toBe('IT');
    expect(resolveCountryCode(undefined, 'France', 43.7, 7.3, lookup('IT'))).toBe('IT');
  });

  it('writes nothing when the point lands in no country', () => {
    expect(resolveCountryCode(undefined, undefined, 0, -140, lookup('XX'))).toBeNull();
    expect(resolveCountryCode(undefined, undefined, -60, 0, lookup('XX'))).toBeNull();
  });
});
