import { describe, expect, it } from 'vitest';
import { decodeScubaspotCenters, parseCenterFacts } from './index';

// First three rows of the real /api/map/centers payload.
const payload = {
  v: 1,
  centers: [
    ['/pages/alex-salamander-diving', 'Alex Salamander Diving', 57.54257, -20.12681, 'Dive center', 'Terre Rouge', 1, 'Mauritius'],
    ['/pages/allan-power-dive-tours', 'Allan Power Dive Tours', 167.16529, -15.51522, 'Dive center', 'Luganville', 1, 'Vanuatu'],
    ['/pages/aqua-ventures', 'Aqua Ventures', 40.00802, -3.36102, 'Resort', 'Kilifi', 1, 'Kenya'],
  ],
};

describe('scubaspot centers payload', () => {
  it('reads the positional rows', () => {
    const centers = decodeScubaspotCenters(payload);
    expect(centers).toHaveLength(3);
    expect(centers[0]).toMatchObject({
      name: 'Alex Salamander Diving',
      lat: -20.12681,
      lng: 57.54257,
      type: 'Dive center',
      locality: 'Terre Rouge',
      country: 'Mauritius',
      verified: true,
    });
  });

  it('drops rows without a name, a path or real coordinates', () => {
    const centers = decodeScubaspotCenters({
      centers: [
        ['/pages/a', '', 1, 1, 'Resort', null, 1, 'Italy'],
        ['', 'No Path', 1, 1, 'Resort', null, 1, 'Italy'],
        ['/pages/c', 'Off Grid', Number.NaN, 1, 'Resort', null, 1, 'Italy'],
        ['/pages/d', 'Past The Pole', 1, 91, 'Resort', null, 1, 'Italy'],
        ['/pages/e', 'Good One', 12.5, 41.9, 'Liveaboard', null, 0, 'Italy'],
      ],
    });
    expect(centers.map((c) => c.name)).toEqual(['Good One']);
    expect(centers[0].verified).toBe(false);
  });

  it('survives a payload that is not the expected shape', () => {
    expect(decodeScubaspotCenters(null)).toEqual([]);
    expect(decodeScubaspotCenters({ centers: 'nope' })).toEqual([]);
  });
});

describe('centre page facts', () => {
  const html = (data: unknown) =>
    `<html><head><script type="application/ld+json">${JSON.stringify(data)}</script></head></html>`;

  it('takes the website, phone and address from the business block', () => {
    const facts = parseCenterFacts(
      html({
        '@type': 'LocalBusiness',
        name: 'Acquazzurra',
        url: 'https://scubaspot.co/pages/acquazzurra',
        telephone: '+39 06 7696 1193',
        address: 'Giuseppe Picchia, Via Tuscolana 626, 00181 Roma, Italy',
        sameAs: ['https://www.acquazzurra.it/'],
      }),
    );
    expect(facts).toEqual({
      website: 'https://www.acquazzurra.it/',
      phone: '+39 06 7696 1193',
      address: 'Giuseppe Picchia, Via Tuscolana 626, 00181 Roma, Italy',
    });
  });

  it('never treats the listing url as the centre website', () => {
    const facts = parseCenterFacts(
      html({ '@type': 'LocalBusiness', url: 'https://scubaspot.co/pages/x', sameAs: [] }),
    );
    expect(facts.website).toBeNull();
    expect(facts.phone).toBeNull();
  });

  it('returns empty facts when there is no usable block', () => {
    expect(parseCenterFacts('<html></html>')).toEqual({
      website: null,
      phone: null,
      address: null,
    });
    expect(parseCenterFacts('<script type="application/ld+json">{oops</script>')).toEqual({
      website: null,
      phone: null,
      address: null,
    });
  });
});