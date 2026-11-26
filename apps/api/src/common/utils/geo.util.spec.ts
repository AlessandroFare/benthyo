import { parseEwkbPoint, parseLocation } from './geo.util';

// Tremiti San Domino, read straight out of PostgREST (little-endian EWKB).
const EWKB = '0101000020E61000000000000000002F408FC2F5285C0F4540';

describe('parseLocation', () => {
  it('reads EWKB hex points', () => {
    const point = parseEwkbPoint(EWKB);
    expect(point?.lng).toBeCloseTo(15.5, 4);
    expect(point?.lat).toBeCloseTo(42.12, 2);
  });

  it('reads WKT points', () => {
    expect(parseLocation('POINT(15.5 42.12)')).toEqual({
      lat: 42.12,
      lng: 15.5,
    });
  });

  it('reads GeoJSON points', () => {
    expect(parseLocation({ type: 'Point', coordinates: [15.5, 42.12] })).toEqual(
      { lat: 42.12, lng: 15.5 },
    );
  });

  it('rejects junk instead of returning NaN', () => {
    expect(parseLocation('0101')).toBeNull();
    expect(parseLocation('not-a-location')).toBeNull();
    expect(parseLocation(null)).toBeNull();
  });
});
