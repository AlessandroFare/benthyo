import { describe, expect, it } from 'vitest';
import { buildUpdate, licenseFromCredit, pickPhoto } from './index';

describe('licenseFromCredit', () => {
  it('extracts the CC licence from a credit line', () => {
    expect(licenseFromCredit('© Bernard Picton / iNaturalist (CC BY)')).toBe('CC BY');
    expect(licenseFromCredit('(CC BY-SA 4.0)')).toBe('CC BY-SA 4.0');
  });

  it('refuses a credit with no redistributable licence', () => {
    expect(licenseFromCredit('© Someone / iNaturalist')).toBeNull();
    expect(licenseFromCredit(null)).toBeNull();
  });
});

describe('pickPhoto', () => {
  const photo = (over: Partial<Parameters<typeof pickPhoto>[0][number]>) => ({
    species_id: 's',
    url: 'https://x/a.jpg',
    credit: '© X (CC BY)',
    is_primary: false,
    display_order: 0,
    ...over,
  });

  it('prefers the primary photo', () => {
    const picked = pickPhoto([
      photo({ url: 'https://x/other.jpg', is_primary: false, display_order: 0 }),
      photo({ url: 'https://x/primary.jpg', is_primary: true, display_order: 5 }),
    ]);
    expect(picked?.url).toBe('https://x/primary.jpg');
  });

  it('drops an unlicensed photo', () => {
    expect(pickPhoto([photo({ credit: '© X' })])).toBeNull();
  });
});

describe('buildUpdate (fill-when-empty)', () => {
  const emptyRow = {
    common_name: null,
    common_name_it: null,
    common_name_es: null,
    image_url: null,
    min_depth_m: null,
    max_depth_m: null,
    typical_length_cm: null,
    conservation_status: null,
  };
  const blue = {
    names: { en: 'Dusky grouper', it: 'Cernia bruna', es: 'Mero moreno' },
    species: {
      id: '1',
      scientific_name: 'Epinephelus marginatus',
      size_max_cm: 150,
      depth_min_m: 8,
      depth_max_m: 300,
      conservation_status: 'EN',
    },
    photo: { url: 'https://x/p.jpg', license: 'CC BY', credit: '© X (CC BY)' },
  };

  it('fills every empty field', () => {
    const u = buildUpdate(emptyRow, blue);
    expect(u).toMatchObject({
      common_name_it: 'Cernia bruna',
      common_name_es: 'Mero moreno',
      typical_length_cm: 150,
      min_depth_m: 8,
      max_depth_m: 300,
      conservation_status: 'EN',
      image_url: 'https://x/p.jpg',
      image_source: 'species.blue',
    });
  });

  it('never overwrites existing data', () => {
    const u = buildUpdate(
      {
        ...emptyRow,
        common_name_it: 'già presente',
        image_url: 'https://ours/already.jpg',
        conservation_status: 'LC',
      },
      blue,
    );
    expect(u.common_name_it).toBeUndefined();
    expect(u.image_url).toBeUndefined();
    expect(u.conservation_status).toBeUndefined();
  });

  it('ignores a status outside our enum', () => {
    const u = buildUpdate(emptyRow, { ...blue, species: { ...blue.species, conservation_status: 'EW' } });
    expect(u.conservation_status).toBeUndefined();
  });
});
