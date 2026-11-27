import { describe, expect, it } from 'vitest';
import {
  parseInatNames,
  pickLicensedPhoto,
  pickGbifDescription,
  stripHtml,
} from './index';

describe('parseInatNames', () => {
  it('reads preferred English + localized Italian/Spanish names', () => {
    expect(
      parseInatNames({
        id: 1,
        name: 'Carcharhinus plumbeus',
        preferred_common_name: 'Sandbar Shark',
        names: [
          { locale: 'en', name: 'Sandbar Shark' },
          { locale: 'it', name: 'Squalo grigio' },
          { locale: 'es', name: 'Tiburón aleta de cartón' },
        ],
      }),
    ).toEqual({ en: 'Sandbar Shark', it: 'Squalo grigio', es: 'Tiburón aleta de cartón' });
  });

  it('falls back to the names array and ignores region subtags', () => {
    expect(
      parseInatNames({
        id: 2,
        name: 'X y',
        names: [
          { locale: 'en-US', name: 'Reef fish' },
          { locale: 'es-MX', name: 'Pez' },
        ],
      }),
    ).toEqual({ en: 'Reef fish', it: null, es: 'Pez' });
  });

  it('returns all nulls when there is no taxon', () => {
    expect(parseInatNames(null)).toEqual({ en: null, it: null, es: null });
  });

  it('does not take a preferred name in another language as the English one', () => {
    // iNat shows the only name it has, which for this taxon is Italian; putting
    // it in `common_name` made the English label Italian.
    expect(
      parseInatNames({
        id: 3,
        name: 'Asterozoa',
        preferred_common_name: 'Stelle di mare e ofiure',
        names: [{ locale: 'it', name: 'Stelle di mare e ofiure' }],
      }),
    ).toEqual({ en: null, it: 'Stelle di mare e ofiure', es: null });
  });

  it('prefers the English locale name over a preferred name in another language', () => {
    expect(
      parseInatNames({
        id: 4,
        name: 'Asterozoa',
        preferred_common_name: 'Stelle di mare e ofiure',
        names: [
          { locale: 'it', name: 'Stelle di mare e ofiure' },
          { locale: 'en', name: 'Starfish and brittle stars' },
        ],
      }),
    ).toEqual({ en: 'Starfish and brittle stars', it: 'Stelle di mare e ofiure', es: null });
  });
});

describe('pickLicensedPhoto', () => {
  it('keeps CC0 / CC-BY / CC-BY-SA', () => {
    expect(pickLicensedPhoto({ medium_url: 'u', license_code: 'cc-by' })).toEqual({
      url: 'u',
      license: 'cc-by',
      attribution: '',
    });
    expect(pickLicensedPhoto({ url: 'v', license_code: 'cc0' })?.url).toBe('v');
    expect(pickLicensedPhoto({ url: 'w', license_code: 'cc-by-sa' })?.license).toBe('cc-by-sa');
  });

  it('rejects non-commercial, no-derivatives and unknown licences', () => {
    expect(pickLicensedPhoto({ url: 'u', license_code: 'cc-by-nc' })).toBeNull();
    expect(pickLicensedPhoto({ url: 'u', license_code: 'cc-by-nd' })).toBeNull();
    expect(pickLicensedPhoto({ url: 'u', license_code: null })).toBeNull();
    expect(pickLicensedPhoto(null)).toBeNull();
  });
});

describe('stripHtml', () => {
  it('removes tags and decodes the common entities', () => {
    expect(stripHtml('The <b>sandbar</b> shark &amp; rays&nbsp;here')).toBe(
      'The sandbar shark & rays here',
    );
    expect(stripHtml("it&#39;s a <i>fish</i>")).toBe("it's a fish");
  });
});

describe('pickGbifDescription', () => {
  it('prefers an English description of usable length', () => {
    const out = pickGbifDescription([
      { description: 'Distribution. ' + 'x'.repeat(80), language: 'fre' },
      { description: 'A small reef fish that lives in the Indo-Pacific and feeds on algae.', language: 'eng' },
    ]);
    expect(out).toBe('A small reef fish that lives in the Indo-Pacific and feeds on algae.');
  });

  it('rejects short text and the IUCN boilerplate line', () => {
    expect(pickGbifDescription([{ description: 'Too short.', language: 'eng' }])).toBeNull();
    expect(
      pickGbifDescription([
        { description: 'IUCN standard name :: Something ' + 'y'.repeat(60), language: 'eng' },
      ]),
    ).toBeNull();
  });

  it('rejects citation and specimen boilerplate', () => {
    expect(
      pickGbifDescription([
        { description: 'References: Angulo et al. (2013: 1002; listed, including taxonomic info', language: 'eng' },
      ]),
    ).toBeNull();
    expect(
      pickGbifDescription([
        { description: 'Associated mysid species. The only other species caught in both samples here.', language: 'eng' },
      ]),
    ).toBeNull();
  });

  it('prefers a typed description over a distribution note', () => {
    const out = pickGbifDescription([
      { description: 'Distribution. Circumglobal in tropical through warm temperate seas including.', type: 'DISTRIBUTION', language: 'eng' },
      { description: 'A slender reef fish with a pointed snout that hunts small crustaceans.', type: 'DESCRIPTION', language: 'eng' },
    ]);
    expect(out).toBe('A slender reef fish with a pointed snout that hunts small crustaceans.');
  });
});