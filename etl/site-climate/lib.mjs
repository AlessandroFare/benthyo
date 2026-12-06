// Pure helpers for the dive-site sea-temperature climatology.
//
// The source is NOAA/JPL MUR daily SST climatology v4.1 (2003-2014) on
// CoastWatch ERDDAP: 0.01 deg, public, no key. It is a climatology, so every
// value is a model average — the app must label it as such.

const BASE = 'https://coastwatch.pfeg.noaa.gov/erddap/griddap/jplMURSST41clim.csv';

// Mid-month samples. `dayOfYear` is 1-based in the dataset, so day 15 is
// mid-January and day 356 is mid-December-ish. Stride 31 keeps twelve samples.
export const SAMPLE_DAYS = [15, 46, 77, 108, 139, 170, 201, 232, 263, 294, 325, 356];

export const MONTH_NAMES = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

/** Clamp a coordinate box to the dataset's valid range. */
export function windowFor(lat, lon, radius = 0.03) {
  // Clamp the centre first, or a polar site asks for start > end.
  const cLat = Math.min(89.9, Math.max(-89.9, lat));
  const cLon = Math.min(180, Math.max(-179.9, lon));
  return {
    latMin: Math.max(-89.9, cLat - radius),
    latMax: Math.min(89.9, cLat + radius),
    lonMin: Math.max(-179.9, cLon - radius),
    lonMax: Math.min(180, cLon + radius),
  };
}

/** ERDDAP griddap URL for one site: twelve days, one small lat/lon window. */
export function queryUrl(lat, lon, radius = 0.03) {
  const w = windowFor(lat, lon, radius);
  const f = (n) => Number(n).toFixed(2);
  const constraint =
    `mean_sst[(15):31:(356)]` +
    `[(${f(w.latMin)}):1:(${f(w.latMax)})]` +
    `[(${f(w.lonMin)}):1:(${f(w.lonMax)})]`;
  // Brackets are the only characters ERDDAP needs encoded; colons and parens
  // stay raw, exactly as in the tested query.
  return `${BASE}?${constraint.replace(/\[/g, '%5B').replace(/\]/g, '%5D')}`;
}

/**
 * Parse the ERDDAP CSV answer into flat cells. ERDDAP answers an error as a
 * JSON body with a 200 in some proxy setups, so a non-CSV first line throws
 * with the payload instead of returning zero rows.
 */
export function parseCsv(text) {
  const lines = String(text).replace(/^\uFEFF/, '').split(/\r?\n/).filter(Boolean);
  if (lines.length === 0) return [];
  if (lines[0].trim().startsWith('{')) {
    let message = lines.join(' ');
    try {
      message = JSON.parse(lines.join('\n'))?.message ?? message;
    } catch {
      // keep the raw body
    }
    throw new Error(`ERDDAP: ${message.slice(0, 300)}`);
  }
  const cells = [];
  for (const line of lines.slice(2)) {
    const [doy, lat, lon, raw] = line.split(',');
    const value = Number(raw);
    cells.push({
      day: Number(doy),
      lat: Number(lat),
      lon: Number(lon),
      value: raw === 'NaN' || !Number.isFinite(value) ? null : value,
    });
  }
  return cells;
}

/** 1-based day of year -> calendar month (1-12). */
export function monthForDay(day) {
  return new Date(Date.UTC(2023, 0, 1) + (day - 1) * 86_400_000).getUTCMonth() + 1;
}

/**
 * For each mid-month sample take the nearest cell that is not NaN. A coastal
 * site often lands on a land cell; the neighbouring water cell is the honest
 * substitute, still inside the same small window.
 */
export function pickMonthly(cells, lat, lon) {
  const byMonth = new Map();

  for (const day of SAMPLE_DAYS) {
    let best = null;
    let bestDistance = Infinity;
    for (const cell of cells) {
      if (cell.day !== day || cell.value == null) continue;
      const d = (cell.lat - lat) ** 2 + (cell.lon - lon) ** 2;
      if (d < bestDistance) {
        bestDistance = d;
        best = cell;
      }
    }
    if (best) {
      byMonth.set(monthForDay(day), Math.round(best.value * 10) / 10);
    }
  }

  return [...byMonth.entries()]
    .map(([month, meanSstC]) => ({ month, meanSstC }))
    .sort((a, b) => a.month - b.month);
}

/** At least ten months give a usable yearly range; fewer is a coastal gap. */
export function isUsable(months, minimum = 10) {
  return months.length >= minimum;
}

/** Twelve rows -> headline numbers. Returns null when there is nothing. */
export function summarise(months) {
  if (months.length === 0) return null;
  const warmest = months.reduce((a, b) => (b.meanSstC > a.meanSstC ? b : a));
  const coldest = months.reduce((a, b) => (b.meanSstC < a.meanSstC ? b : a));
  return { warmest, coldest };
}
