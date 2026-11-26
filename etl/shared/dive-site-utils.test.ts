import { describe, expect, it } from 'vitest';
import { cleanSiteName } from './dive-site-utils';

describe('cleanSiteName', () => {
  it('drops the wiki page path and keeps the site', () => {
    expect(cleanSiteName('[[Diving the Cape Peninsula and False Bay/Windmill Beach')).toBe(
      'Windmill Beach',
    );
    expect(cleanSiteName('[[Diving_the_south_coast_of_South_Africa/Dalgleish_Bank')).toBe(
      'Dalgleish Bank',
    );
    expect(cleanSiteName('[[Diving the Tsitsikamma/Rheeder\'s Reef')).toBe("Rheeder's Reef");
  });

  it('keeps an anchor as a sub-site, without repeating the parent', () => {
    expect(cleanSiteName('[[Diving the Cape Peninsula and False Bay/Anvil Rock#Anvil Rock Pinnacle')).toBe(
      'Anvil Rock Pinnacle',
    );
    expect(cleanSiteName('[[Diving the Cape Peninsula and False Bay/Hakka Reef#Die Middelmas')).toBe(
      'Hakka Reef – Die Middelmas',
    );
    expect(cleanSiteName('[[Diving in Durban#Blood Reef')).toBe('Blood Reef');
    expect(cleanSiteName('[[Diving in Durban#')).toBe('Diving in Durban');
  });

  it('decodes the HTML entities providers leave in names', () => {
    expect(cleanSiteName('PT Boats 67 &amp;  119')).toBe('PT Boats 67 & 119');
    expect(cleanSiteName('Canyon 19&nbsp;m pinnacle')).toBe('Canyon 19 m pinnacle');
  });

  it('leaves a clean name alone', () => {
    expect(cleanSiteName('Blue Hole')).toBe('Blue Hole');
    expect(cleanSiteName('Zenobia')).toBe('Zenobia');
    expect(cleanSiteName('USS Spiegel Grove')).toBe('USS Spiegel Grove');
  });
});