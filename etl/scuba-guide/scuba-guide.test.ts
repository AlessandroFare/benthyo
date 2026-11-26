import { describe, expect, it } from 'vitest';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { loadResearchedCoords, mapConservation, mapDepths, mapSiteType, operatorTypeFromKind } from './index';

describe('scuba.guide site types', () => {
  it('maps hyphenated types onto our enum', () => {
    expect(mapSiteType('artificial-reef')).toBe('reef');
    expect(mapSiteType('blue-hole')).toBe('cave');
    expect(mapSiteType('seamount')).toBe('pinnacle');
    expect(mapSiteType('kelp')).toBe('reef');
    expect(mapSiteType('reef')).toBe('reef');
    expect(mapSiteType('wreck')).toBe('wreck');
  });

  it('treats a cenote as a cave and falls back to other', () => {
    expect(mapSiteType('cenote')).toBe('cave');
    expect(mapSiteType(undefined)).toBe('other');
  });
});

describe('scuba.guide depth', () => {
  it('keeps a stated depth and marks it sourced', () => {
    expect(mapDepths(5, 30)).toEqual({ depth_min: 5, depth_max: 30, depth_estimated: false });
    expect(mapDepths(null, 17.4)).toEqual({ depth_min: 0, depth_max: 17, depth_estimated: false });
  });

  it('falls back, flagged, when no max depth was stated', () => {
    expect(mapDepths(null, null)).toEqual({ depth_min: 0, depth_max: 30, depth_estimated: true });
    expect(mapDepths(3, 0)).toEqual({ depth_min: 3, depth_max: 30, depth_estimated: true });
  });

  it('never emits a min above the max', () => {
    expect(mapDepths(40, 18).depth_min).toBe(0);
  });
});

describe('scuba.guide conservation status', () => {
  it('keeps known IUCN codes and drops the rest', () => {
    expect(mapConservation('VU')).toBe('VU');
    expect(mapConservation('lc')).toBe('LC');
    expect(mapConservation(null)).toBeNull();
    expect(mapConservation('EX')).toBeNull();
  });
});

describe('scuba.guide operator kinds', () => {
  it('maps kinds onto our operator types', () => {
    expect(operatorTypeFromKind('dive-center')).toBe('dive_center');
    expect(operatorTypeFromKind('dive-resort')).toBe('resort');
    expect(operatorTypeFromKind('liveaboard')).toBe('liveaboard');
    expect(operatorTypeFromKind(undefined)).toBe('dive_center');
  });
});

describe('scuba.guide researched coordinates', () => {
  it('keeps only entries with a real in-range coordinate', () => {
    const file = path.join(os.tmpdir(), `sg-coords-${Date.now()}.json`);
    fs.writeFileSync(
      file,
      JSON.stringify([
        { slug: 'ok', lat: 16.6, lng: -22.9, source_url: 'https://example.org/a' },
        { slug: 'no-lat', lat: null, lng: 5 },
        { slug: 'out-of-range', lat: 95, lng: 5 },
      ]),
    );
    try {
      const m = loadResearchedCoords(file);
      expect([...m.keys()]).toEqual(['ok']);
      expect(m.get('ok')).toEqual({ lat: 16.6, lng: -22.9, source_url: 'https://example.org/a' });
      expect(loadResearchedCoords(undefined).size).toBe(0);
    } finally {
      fs.unlinkSync(file);
    }
  });
});
