import { describe, expect, it } from 'vitest';
import { depths, isRealName, mapWorldwide, num, type WfsFeature } from './index';

const WFS = 'https://ows.emodnet-humanactivities.eu/wfs';

/** A wwshipwrecks feature with the fields the mapper reads. */
function wreck(properties: Record<string, unknown>): WfsFeature {
  return {
    geometry: { type: 'Point', coordinates: [15.5, 38.2] },
    properties: { wreck_id: 'w-1', name: 'Test Wreck', ...properties },
  };
}

describe('isRealName', () => {
  it('rejects the filler EMODnet writes for an unknown wreck name', () => {
    // 3,113 wreck_registry rows are named "n/a" because prop() returns the
    // string and a truthiness check accepts it.
    expect(isRealName('n/a')).toBe(false);
    expect(isRealName('N/A')).toBe(false);
    expect(isRealName('  unknown ')).toBe(false);
    expect(isRealName('-')).toBe(false);
  });

  it('keeps a real name', () => {
    expect(isRealName('Thistlegorm')).toBe(true);
    expect(isRealName('No Name Reef')).toBe(true);
    expect(isRealName(null)).toBe(false);
  });
});

describe('mapWorldwide rejects junk rows', () => {
  it('drops a wreck the source left unnamed', () => {
    expect(mapWorldwide(wreck({ depth: '20', water_dept: '30', name: 'n/a' }), new Set())).toBeNull();
  });
});

describe('mapWorldwide depth cap', () => {
  it('drops a wreck whose least depth is past diving range', () => {
    // depth is a string on this layer, and the WFS CQL filter compares it
    // lexically, so "175" passes `depth < 50` on the server. The mapper must be
    // the thing that rejects it.
    expect(mapWorldwide(wreck({ depth: '175', water_dept: '205' }), new Set())).toBeNull();
  });

  it('drops an unmeasured wreck sitting on a deep seabed', () => {
    expect(mapWorldwide(wreck({ depth: 'n/a', water_dept: '550' }), new Set())).toBeNull();
  });

  it('keeps a shallow wreck', () => {
    expect(mapWorldwide(wreck({ depth: '18', water_dept: '30' }), new Set())?.depth_max).toBe(30);
  });

  it('keeps an unmeasured wreck on a diveable seabed, flagged estimated', () => {
    const row = mapWorldwide(wreck({ depth: 'n/a', water_dept: '45' }), new Set());
    expect(row?.depth_max).toBe(45);
    expect(row?.metadata.depth_estimated).toBe(true);
  });
});

describe('EMODnet wreck mapping', () => {
  it('parses numeric depths and rejects junk', () => {
    expect(num('34')).toBe(34);
    expect(num('0')).toBeNull();
    expect(num('n/a')).toBeNull();
    expect(num(null)).toBeNull();
  });

  it('keeps depth_min <= depth_max when the seabed is shallower than the wreck', () => {
    expect(depths(20, 40)).toEqual([20, 40]);
    expect(depths(30, 10)).toEqual([30, 30]); // bad data cannot break the CHECK
    expect(depths(null, 40)).toEqual([0, 40]);
    expect(depths(null, null)).toEqual([0, 30]);
  });

  it('returns diveable, named worldwide wrecks with coordinates', async (ctx) => {
    const params = new URLSearchParams({
      service: 'WFS',
      version: '2.0.0',
      request: 'GetFeature',
      typeName: 'emodnet:wwshipwrecks',
      outputFormat: 'application/json',
      count: '3',
      CQL_FILTER: 'depth < 50',
    });
    const res = await fetch(`${WFS}?${params.toString()}`, {
      headers: { 'User-Agent': 'BenthyoETL/1.0 (test)' },
    });
    // The WFS is regularly 'at capacity' (503). That is the upstream being
    // down, not our mapping breaking, so skip instead of failing the suite.
    if (res.status >= 500) ctx.skip();
    expect(res.ok).toBe(true);
    const data = (await res.json()) as {
      features: Array<{ geometry: { coordinates: number[] }; properties: Record<string, string> }>;
    };
    expect(data.features.length).toBeGreaterThan(0);

    for (const feature of data.features) {
      const [lon, lat] = feature.geometry.coordinates;
      expect(typeof lat).toBe('number');
      expect(typeof lon).toBe('number');
      expect(feature.properties.wreck_id).toBeTruthy();
      // Do NOT assert `depth < 50` here: the layer's depth is a string, so the
      // server's CQL filter is lexicographic and returns 175 m and 330 m wrecks
      // for `depth < 50`. Depth is enforced by mapWorldwide instead — see the
      // offline tests above.
      expect(feature.properties.depth).toBeTruthy();
    }
  }, 30000);

  it('returns European heritage wrecks with source ids and coordinates', async (ctx) => {
    const params = new URLSearchParams({
      service: 'WFS',
      version: '2.0.0',
      request: 'GetFeature',
      typeName: 'emodnet:heritageshipwrecks',
      outputFormat: 'application/json',
      count: '3',
    });
    const res = await fetch(`${WFS}?${params.toString()}`, {
      headers: { 'User-Agent': 'BenthyoETL/1.0 (test)' },
    });
    if (res.status >= 500) ctx.skip();
    expect(res.ok).toBe(true);
    const data = (await res.json()) as {
      features: Array<{ geometry: { coordinates: number[] }; properties: Record<string, string> }>;
    };
    expect(data.features.length).toBeGreaterThan(0);

    for (const feature of data.features) {
      const [lon, lat] = feature.geometry.coordinates;
      expect(typeof lat).toBe('number');
      expect(typeof lon).toBe('number');
      // The mapper keys the row on source_id and reads the depth from
      // least_depth or depth_info; both must exist on the layer.
      expect(feature.properties.source_id).toBeTruthy();
      expect('depth_info' in feature.properties).toBe(true);
    }
  }, 30000);
});
