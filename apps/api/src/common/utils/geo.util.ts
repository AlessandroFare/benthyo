export interface Coordinates {
  lat: number;
  lng: number;
}

/**
 * Parses a PostGIS geometry into coordinates.
 *
 * PostgREST returns `geometry` as EWKB hex (e.g. `0101000020E6100000...`), not
 * WKT, so the hex form is what the API sees in practice. WKT and GeoJSON are
 * kept for callers that already normalize with `ST_AsGeoJSON`.
 */
export function parseLocation(
  location:
    | string
    | { type: string; coordinates: [number, number] }
    | null,
): Coordinates | null {
  if (!location) {
    return null;
  }

  if (typeof location === 'object' && location.type === 'Point') {
    const [lng, lat] = location.coordinates;
    return { lat, lng };
  }

  if (typeof location === 'string') {
    const match = location.match(/POINT\s*\(\s*([-\d.]+)\s+([-\d.]+)\s*\)/i);
    if (match) {
      return { lat: parseFloat(match[2]), lng: parseFloat(match[1]) };
    }
    return parseEwkbPoint(location);
  }

  return null;
}

/**
 * Decodes an EWKB point in hex. Layout: 1 byte byte-order, 4 bytes type
 * (with 0x20000000 flagging an SRID), optional 4-byte SRID, then x (lng)
 * and y (lat) as 8-byte doubles.
 */
export function parseEwkbPoint(hex: string): Coordinates | null {
  if (!/^[0-9a-f]+$/i.test(hex) || hex.length % 2 !== 0) return null;
  const buf = Buffer.from(hex, 'hex');
  if (buf.length < 21) return null;

  const little = buf[0] === 1;
  const readUInt32 = (offset: number) =>
    little ? buf.readUInt32LE(offset) : buf.readUInt32BE(offset);
  const readDouble = (offset: number) =>
    little ? buf.readDoubleLE(offset) : buf.readDoubleBE(offset);

  const type = readUInt32(1);
  if ((type & 0xff) !== 1) return null; // only points carry a dive-site fix
  const hasSrid = (type & 0x20000000) !== 0;
  const coordsAt = 5 + (hasSrid ? 4 : 0);
  if (buf.length < coordsAt + 16) return null;

  const lng = readDouble(coordsAt);
  const lat = readDouble(coordsAt + 8);
  if (!Number.isFinite(lat) || !Number.isFinite(lng)) return null;
  return { lat, lng };
}

export function toGeoJsonPoint(lat: number, lng: number): {
  type: 'Point';
  coordinates: [number, number];
} {
  return { type: 'Point', coordinates: [lng, lat] };
}
