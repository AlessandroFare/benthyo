import { describe, expect, it } from 'vitest';
import { inatCoords } from './index';

describe('iNaturalist coordinate extraction', () => {
  it('reads geojson.coordinates as [lon, lat]', () => {
    // Shape verified live against api.inaturalist.org/v1/observations.
    expect(inatCoords({ geojson: { coordinates: [15.2997422218, 37.8504176446] } })).toEqual({
      lat: 37.8504176446,
      lng: 15.2997422218,
    });
  });

  it('falls back to the "lat,lng" location string', () => {
    expect(inatCoords({ location: '37.8504176446,15.2997422218' })).toEqual({
      lat: 37.8504176446,
      lng: 15.2997422218,
    });
  });

  it('accepts the equator (no truthiness test on coordinates)', () => {
    expect(inatCoords({ geojson: { coordinates: [0, 0] } })).toEqual({ lat: 0, lng: 0 });
  });

  it('returns null when the observation is obscured', () => {
    expect(inatCoords({})).toBeNull();
    expect(inatCoords({ location: '' })).toBeNull();
  });
});
