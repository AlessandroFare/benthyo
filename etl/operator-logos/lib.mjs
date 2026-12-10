// Pure extraction helpers for the operator-logos ETL: pull a centre's public
// share image (og:image) and brand icon out of its own website markup.

export const UA = 'BenthyoETL/1.0 (https://benthyo.com; contact@benthyo.com)';

export function websiteUrl(raw) {
  const value = String(raw ?? '').trim();
  if (!value) return null;
  try {
    const url = new URL(/^https?:\/\//i.test(value) ? value : `https://${value}`);
    return url.hostname ? url : null;
  } catch {
    return null;
  }
}

function metaContent(html, property) {
  const patterns = [
    new RegExp(`<meta[^>]+property=["']${property}["'][^>]+content=["']([^"']+)["']`, 'i'),
    new RegExp(`<meta[^>]+content=["']([^"']+)["'][^>]+property=["']${property}["']`, 'i'),
  ];
  for (const pattern of patterns) {
    const m = String(html ?? '').match(pattern);
    if (m) return m[1].trim();
  }
  return null;
}

export function extractOgImage(html) {
  const raw = metaContent(html, 'og:image');
  return raw || null;
}

export function extractIconLinks(html) {
  const links = [];
  for (const m of String(html ?? '').matchAll(/<link\b[^>]*>/gi)) {
    const tag = m[0];
    const rel = tag.match(/\brel=["']([^"']+)["']/i)?.[1] ?? '';
    const href = tag.match(/\bhref=["']([^"']+)["']/i)?.[1] ?? '';
    if (!href || !/(icon|apple-touch-icon|shortcut)/i.test(rel)) continue;
    const sizes = tag.match(/\bsizes=["'](\d+)x\d+["']/i)?.[1];
    links.push({
      href: href.trim(),
      rel: rel.toLowerCase(),
      size: sizes ? Number(sizes) : 0,
    });
  }
  return links;
}

/**
 * Best brand icon for a page: apple-touch-icon first (usually 180px and a
 * real logo render), then the largest declared icon, then any icon.
 * Returns an absolute URL or null.
 */
export function pickIcon(links, baseUrl) {
  const resolved = [];
  for (const link of links ?? []) {
    try {
      resolved.push({ ...link, url: new URL(link.href, baseUrl).toString() });
    } catch {
      // relative junk: skip
    }
  }
  if (!resolved.length) return null;
  const apple = resolved.find((l) => l.rel.includes('apple-touch-icon'));
  if (apple) return apple.url;
  resolved.sort((a, b) => b.size - a.size);
  return resolved[0].url;
}

// Share images that are platform chrome, not the centre: a YouTube default
// thumbnail says nothing about the business and would mislabel the listing.
const GENERIC_HOSTS = /(^|\.)(youtube\.com|google\.com|facebook\.com|instagram\.com|twitter\.com|x\.com|tiktok\.com)$/i;

export function isUsableCover(url) {
  try {
    const u = new URL(url);
    if (!/^https?:$/.test(u.protocol)) return false;
    if (GENERIC_HOSTS.test(u.hostname)) return false;
    return true;
  } catch {
    return false;
  }
}
