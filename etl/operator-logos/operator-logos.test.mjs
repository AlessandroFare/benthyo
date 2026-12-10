import { describe, expect, it } from 'vitest';

import {
  extractIconLinks,
  extractOgImage,
  isUsableCover,
  pickIcon,
  websiteUrl,
} from './lib.mjs';

describe('websiteUrl', () => {
  it('normalises bare hosts and rejects junk', () => {
    expect(websiteUrl('dauin-diving.com').hostname).toBe('dauin-diving.com');
    expect(websiteUrl('https://www.example.com/diving').hostname).toBe('www.example.com');
    expect(websiteUrl('')).toBeNull();
    expect(websiteUrl('not a url with spaces')).toBeNull();
  });
});

describe('extractOgImage', () => {
  it('reads og:image in either attribute order', () => {
    expect(
      extractOgImage('<meta property="og:image" content="https://x.co/og.jpg">'),
    ).toBe('https://x.co/og.jpg');
    expect(
      extractOgImage('<meta content="https://x.co/og2.jpg" property="og:image">'),
    ).toBe('https://x.co/og2.jpg');
    expect(extractOgImage('<title>Nope</title>')).toBeNull();
  });
});

describe('pickIcon', () => {
  const html = `
    <link rel="icon" href="/favicon-32.png" sizes="32x32">
    <link rel="apple-touch-icon" href="/apple-touch.png">
    <link rel="icon" href="/favicon-192.png" sizes="192x192">`;

  it('prefers the apple touch icon and resolves relative hrefs', () => {
    const links = extractIconLinks(html);
    expect(pickIcon(links, 'https://dive.example/')).toBe('https://dive.example/apple-touch.png');
  });

  it('falls back to the largest declared icon', () => {
    const links = extractIconLinks('<link rel="icon" href="/a.png" sizes="16x16"><link rel="icon" href="/b.png" sizes="64x64">');
    expect(pickIcon(links, 'https://dive.example')).toBe('https://dive.example/b.png');
  });

  it('returns null when there are no icons', () => {
    expect(pickIcon([], 'https://dive.example')).toBeNull();
  });
});

describe('isUsableCover', () => {
  it('rejects platform chrome and junk', () => {
    expect(isUsableCover('https://diving.example/og.jpg')).toBe(true);
    expect(isUsableCover('https://www.youtube.com/img/desktop/yt_1200.png')).toBe(false);
    expect(isUsableCover('ftp://x/y.jpg')).toBe(false);
    expect(isUsableCover('nope')).toBe(false);
  });
});
