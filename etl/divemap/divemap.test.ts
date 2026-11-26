import { describe, expect, it } from 'vitest';
import { mapDepth, stripCountrySuffix } from './index';

describe('divemap record names', () => {
  it('drops the trailing country when it is the record country', () => {
    expect(stripCountrySuffix('SS Thistlegorm - Egypt', 'Egypt')).toBe('SS Thistlegorm');
    expect(stripCountrySuffix('Islay - United Kingdom', 'United Kingdom')).toBe('Islay');
    // Accents and punctuation do not distinguish countries either.
    expect(stripCountrySuffix('Cap Bear - France', 'France')).toBe('Cap Bear');
  });

  it('keeps a trailing part that is not the country', () => {
    expect(stripCountrySuffix('Antonios Reef', 'Greece')).toBe('Antonios Reef');
    expect(stripCountrySuffix('Zenobia - Larnaca', 'Cyprus')).toBe('Zenobia - Larnaca');
    expect(stripCountrySuffix('Katafygi Bay 1', undefined)).toBe('Katafygi Bay 1');
  });
});

describe('divemap depth', () => {
  it('keeps a stated depth and marks it sourced', () => {
    expect(mapDepth(30)).toEqual({ depth_max: 30, depth_estimated: false });
    expect(mapDepth(18.4)).toEqual({ depth_max: 18, depth_estimated: false });
  });

  it('falls back, flagged, when the source states none', () => {
    expect(mapDepth(null)).toEqual({ depth_max: 30, depth_estimated: true });
    expect(mapDepth(undefined)).toEqual({ depth_max: 30, depth_estimated: true });
    expect(mapDepth(0)).toEqual({ depth_max: 30, depth_estimated: true });
    expect(mapDepth(999)).toEqual({ depth_max: 30, depth_estimated: true });
  });
});
