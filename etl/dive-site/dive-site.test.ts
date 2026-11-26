import { describe, expect, it } from 'vitest';
import { decodeHtmlEntities, normalizeSiteName } from '../shared/site-dedupe';

describe('dive.site record names', () => {
  it('decodes the entities the page titles leave behind', () => {
    expect(decodeHtmlEntities('Joe&#039;s Cave')).toBe("Joe's Cave");
    expect(decodeHtmlEntities('Friday&#39;s Reef')).toBe("Friday's Reef");
    expect(decodeHtmlEntities('Tom &amp; Jerry')).toBe('Tom & Jerry');
    expect(decodeHtmlEntities('Caf&#233; Bleu')).toBe('Café Bleu');
    expect(decodeHtmlEntities('Caf&#xe9; Bleu')).toBe('Café Bleu');
  });

  it('normalises decoded names for duplicate matching', () => {
    expect(normalizeSiteName(decodeHtmlEntities('Joe&#039;s Cave'))).toBe('joe s cave');
    expect(normalizeSiteName('Batu  Belah Reef!')).toBe('batu belah reef');
  });
});