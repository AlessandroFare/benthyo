import { describe, expect, it } from 'vitest';

import {
  isMarineObservation,
  isOpenDataPhotoUrl,
  normaliseInatLicence,
  openverseLicenceLabel,
  openverseTitleMatches,
} from './lib.mjs';

describe('openverseTitleMatches', () => {
  it('needs the whole binomial in the title', () => {
    expect(openverseTitleMatches('Chanos chanos', 'Chanos chanos (milkfish)')).toBe(true);
    expect(openverseTitleMatches('Chanos chanos', 'Chanos in Alor')).toBe(false);
    expect(openverseTitleMatches('Cumella', 'Cumella sp.')).toBe(false);
  });
});

describe('openverseLicenceLabel', () => {
  it('accepts commercial-safe licences only', () => {
    expect(openverseLicenceLabel({ license: 'by', license_version: '4.0' })).toBe('CC BY 4.0');
    expect(openverseLicenceLabel({ license: 'by-sa', license_version: '3.0' })).toBe('CC BY-SA 3.0');
    expect(openverseLicenceLabel({ license: 'cc0' })).toBe('CC0');
    expect(openverseLicenceLabel({ license: 'by-nc' })).toBeNull();
    expect(openverseLicenceLabel({ license: 'by-nd' })).toBeNull();
  });
});

describe('iNaturalist filters', () => {
  it('keeps marine, open-licence, open-data photos', () => {
    expect(normaliseInatLicence('cc-by')).toBe('CC BY');
    expect(normaliseInatLicence('cc-by-nc')).toBeNull();
    expect(isOpenDataPhotoUrl('https://inaturalist-open-data.s3.amazonaws.com/photos/1/medium.jpg')).toBe(true);
    expect(isOpenDataPhotoUrl('https://static.inaturalist.org/photos/1/medium.jpg')).toBe(false);
    expect(isMarineObservation({ taxon: { iconic_taxon_name: 'Gastropoda' } })).toBe(true);
    expect(isMarineObservation({ taxon: { iconic_taxon_name: 'Insecta' } })).toBe(false);
  });
});
