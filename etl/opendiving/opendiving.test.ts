import { describe, expect, it } from 'vitest';
import { isBusinessName, mapDepth } from './index';

describe('opendiving business names', () => {
  it('rejects dive centres, shops, schools and services', () => {
    expect(isBusinessName('Mares Dive Center')).toBe(true);
    expect(isBusinessName('Deca diving club')).toBe(true);
    expect(isBusinessName('Campomoro Plongée')).toBe(true);
    expect(isBusinessName('Wulfener Hals Tauchschule Calypso')).toBe(true);
    expect(isBusinessName('Seerettungsdienst')).toBe(true);
  });

  it('keeps a name that also names the site', () => {
    expect(isBusinessName('Hausriff Zabargad Beach Resort')).toBe(false);
    expect(isBusinessName('Catfish Hotel Sink')).toBe(false);
    expect(isBusinessName('Site de Plongée de Meillerie')).toBe(false);
    expect(isBusinessName('Orca Dive Club house reef')).toBe(false);
    expect(isBusinessName('Zenobia')).toBe(false);
    expect(isBusinessName('Blue Hole')).toBe(false);
    // A marina or a hotel name is a normal shore-dive name, not a business.
    expect(isBusinessName('Marina af Hönö')).toBe(false);
    expect(isBusinessName('Brighton Marina')).toBe(false);
    expect(isBusinessName('Shark Hotel')).toBe(false);
    // A wreck called "Rescue ship X" is a site, not a rescue service.
    expect(isBusinessName('Rescue ship Mimis')).toBe(false);
  });
});

describe('opendiving depth range', () => {
  it('keeps a stated range and marks it sourced', () => {
    expect(mapDepth(34.7, 42.7)).toEqual({ depth_min: 35, depth_max: 43, depth_estimated: false });
    expect(mapDepth(null, 30)).toEqual({ depth_min: 0, depth_max: 30, depth_estimated: false });
  });

  it('falls back, flagged, when the source states no bottom depth', () => {
    expect(mapDepth(null, null)).toEqual({ depth_min: 0, depth_max: 30, depth_estimated: true });
    expect(mapDepth(12, undefined)).toEqual({ depth_min: 0, depth_max: 30, depth_estimated: true });
    expect(mapDepth(0, 0)).toEqual({ depth_min: 0, depth_max: 30, depth_estimated: true });
    expect(mapDepth(null, 999)).toEqual({ depth_min: 0, depth_max: 30, depth_estimated: true });
  });
});
