/**
 * Offline country + first-level admin lookup (Natural Earth, public domain).
 *
 * Reverse-geocoding 20k catalogue rows through Nominatim at 1 req/s takes six
 * hours and leans on a donated service. Two GeoJSON files do the same job with
 * no API, no rate limit and no per-row cost: admin-0 countries (ISO A2) and
 * admin-1 states/provinces (the `region` a destination page needs).
 *
 * Natural Earth polygons are LAND only, and a dive site sits in the water, so
 * a point that lands in no polygon falls back to the nearest coastline within
 * 200 km — which is the right country for a site you reach by boat.
 *
 * Files are downloaded once into etl/data/ (gitignored, ~17 MB) and indexed by
 * 1-degree cells, so a point only tests the polygons that can contain it.
 */
import fs from 'node:fs';
import path from 'node:path';

const DATA_DIR = path.join(import.meta.dirname, '..', 'data');
const BASE = 'https://raw.githubusercontent.com/nvkelso/natural-earth-vector/master/geojson';

type Ring = number[][];
interface Poly {
  bbox: [number, number, number, number];
  rings: Ring[];
  value: string;
}

interface Layer {
  cells: Map<string, Poly[]>;
  big: Poly[];
  all: Poly[];
}

export interface AdminPlace {
  countryCode: string;
  country: string | null;
  admin1: string | null;
}

function makePoly(rings: Ring[], value: string): Poly {
  let minX = Infinity, minY = Infinity, maxX = -Infinity, maxY = -Infinity;
  for (const [x, y] of rings[0] ?? []) {
    if (x < minX) minX = x;
    if (x > maxX) maxX = x;
    if (y < minY) minY = y;
    if (y > maxY) maxY = y;
  }
  return { bbox: [minX, minY, maxX, maxY], rings, value };
}

function indexLayer(polys: Poly[]): Layer {
  const cells = new Map<string, Poly[]>();
  const big: Poly[] = [];
  for (const p of polys) {
    const [minX, minY, maxX, maxY] = p.bbox;
    const nx = Math.floor(maxX) - Math.floor(minX) + 1;
    const ny = Math.floor(maxY) - Math.floor(minY) + 1;
    // A continent-sized polygon would sit in thousands of cells; test it always.
    if (nx * ny > 64) { big.push(p); continue; }
    for (let x = Math.floor(minX); x <= Math.floor(maxX); x++) {
      for (let y = Math.floor(minY); y <= Math.floor(maxY); y++) {
        const key = `${x},${y}`;
        const bucket = cells.get(key);
        if (bucket) bucket.push(p);
        else cells.set(key, [p]);
      }
    }
  }
  return { cells, big, all: polys };
}

function inRing(lng: number, lat: number, ring: Ring): boolean {
  let inside = false;
  for (let i = 0, j = ring.length - 1; i < ring.length; j = i++) {
    const [xi, yi] = ring[i];
    const [xj, yj] = ring[j];
    if ((yi > lat) !== (yj > lat) && lng < ((xj - xi) * (lat - yi)) / (yj - yi) + xi) {
      inside = !inside;
    }
  }
  return inside;
}

function inPoly(lng: number, lat: number, p: Poly): boolean {
  const [minX, minY, maxX, maxY] = p.bbox;
  if (lng < minX || lng > maxX || lat < minY || lat > maxY) return false;
  if (!inRing(lng, lat, p.rings[0])) return false;
  for (let i = 1; i < p.rings.length; i++) if (inRing(lng, lat, p.rings[i])) return false;
  return true;
}

function lookup(layer: Layer, lat: number, lng: number): string | null {
  const bucket = layer.cells.get(`${Math.floor(lng)},${Math.floor(lat)}`);
  if (bucket) for (const p of bucket) if (inPoly(lng, lat, p)) return p.value;
  for (const p of layer.big) if (inPoly(lng, lat, p)) return p.value;
  return null;
}

/** Degrees to kilometres at this latitude (longitude shrinks towards the poles). */
function kmPerLng(lat: number): number {
  return 111.32 * Math.cos((lat * Math.PI) / 180);
}

function bboxDistanceKm(p: Poly, lat: number, lng: number): number {
  const [minX, minY, maxX, maxY] = p.bbox;
  const dx = Math.max(minX - lng, 0, lng - maxX);
  const dy = Math.max(minY - lat, 0, lat - maxY);
  return Math.hypot(dx * kmPerLng(lat), dy * 111.32);
}

function ringDistanceKm(ring: Ring, lat: number, lng: number): number {
  const kx = kmPerLng(lat);
  let best = Infinity;
  for (let i = 0; i < ring.length - 1; i++) {
    const [x1, y1] = ring[i];
    const [x2, y2] = ring[i + 1];
    const px = (lng - x1) * kx;
    const py = (lat - y1) * 111.32;
    const ex = (x2 - x1) * kx;
    const ey = (y2 - y1) * 111.32;
    const len2 = ex * ex + ey * ey;
    let t = len2 === 0 ? 0 : (px * ex + py * ey) / len2;
    t = t < 0 ? 0 : t > 1 ? 1 : t;
    best = Math.min(best, Math.hypot(px - t * ex, py - t * ey));
  }
  return best;
}

/**
 * Nearest polygon within `maxKm`, for points at sea. Bbox distance prunes the
 * field first; only the dozen closest candidates pay for a segment walk.
 */
function nearestValue(layer: Layer, lat: number, lng: number, maxKm: number): string | null {
  const CANDIDATES = 12;
  const near: Array<{ p: Poly; d: number }> = [];
  for (const p of layer.all) {
    const d = bboxDistanceKm(p, lat, lng);
    if (d >= maxKm) continue;
    if (near.length < CANDIDATES) {
      near.push({ p, d });
      near.sort((a, b) => a.d - b.d);
    } else if (d < near[near.length - 1].d) {
      near[near.length - 1] = { p, d };
      near.sort((a, b) => a.d - b.d);
    }
  }
  let value: string | null = null;
  let best = maxKm;
  for (const { p } of near) {
    for (const ring of p.rings) {
      const d = ringDistanceKm(ring, lat, lng);
      if (d < best) { best = d; value = p.value; }
    }
  }
  return value;
}

async function readGeoJson(name: string): Promise<{ features: Array<{ geometry: any; properties: any }> }> {
  const file = path.join(DATA_DIR, name);
  if (!fs.existsSync(file)) {
    fs.mkdirSync(DATA_DIR, { recursive: true });
    const res = await fetch(`${BASE}/${name}`);
    if (!res.ok) throw new Error(`download ${name}: HTTP ${res.status}`);
    fs.writeFileSync(file, Buffer.from(await res.arrayBuffer()));
  }
  return JSON.parse(fs.readFileSync(file, 'utf8'));
}

let cached: Promise<(lat: number, lng: number) => AdminPlace> | null = null;

export function loadPlaceLookup(): Promise<(lat: number, lng: number) => AdminPlace> {
  cached ??= (async () => {
    const admin0 = await readGeoJson('ne_10m_admin_0_countries.geojson');
    const admin1 = await readGeoJson('ne_10m_admin_1_states_provinces.geojson');

    const countries: Poly[] = [];
    for (const f of admin0.features) {
      const g = f.geometry;
      const props = f.properties ?? {};
      const iso = [props.ISO_A2, props.ISO_A2_EH].find((v: string) => /^[A-Z]{2}$/.test(v ?? ''));
      if (!iso) continue;
      const value = JSON.stringify({ iso, name: props.ADMIN ?? props.NAME ?? iso });
      const polys = g.type === 'Polygon'
        ? [makePoly(g.coordinates, value)]
        : g.type === 'MultiPolygon'
          ? g.coordinates.map((c: Ring[]) => makePoly(c, value))
          : [];
      countries.push(...polys);
    }

    const regions: Poly[] = [];
    for (const f of admin1.features) {
      const g = f.geometry;
      const name = f.properties?.name;
      if (!name) continue;
      const polys = g.type === 'Polygon'
        ? [makePoly(g.coordinates, name)]
        : g.type === 'MultiPolygon'
          ? g.coordinates.map((c: Ring[]) => makePoly(c, name))
          : [];
      regions.push(...polys);
    }

    const countryLayer = indexLayer(countries);
    const regionLayer = indexLayer(regions);
    const NEAREST_KM = 200;
    return (lat: number, lng: number): AdminPlace => {
      const raw =
        lookup(countryLayer, lat, lng) ?? nearestValue(countryLayer, lat, lng, NEAREST_KM);
      const parsed = raw ? (JSON.parse(raw) as { iso: string; name: string }) : null;
      return {
        countryCode: parsed?.iso ?? 'XX',
        country: parsed?.name ?? null,
        admin1:
          lookup(regionLayer, lat, lng) ?? nearestValue(regionLayer, lat, lng, NEAREST_KM),
      };
    };
  })();
  return cached;
}
