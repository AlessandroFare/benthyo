import { describe, expect, it } from 'vitest';
import { firstSentences, parseCommonName, isTaxonSummary } from './index';

describe('firstSentences', () => {
  it('returns short text unchanged', () => {
    expect(firstSentences('A small reef fish.')).toBe('A small reef fish.');
  });

  it('cuts long text at a sentence boundary', () => {
    const text = `${'A'.repeat(200)}. ${'B'.repeat(200)}. ${'C'.repeat(200)}.`;
    const out = firstSentences(text, 300);
    expect(out.length).toBeLessThanOrEqual(300);
    expect(out.endsWith('.')).toBe(true);
  });

  it('collapses whitespace', () => {
    expect(firstSentences('  a   fish\n that  swims ')).toBe('a fish that swims');
  });
});

describe('parseCommonName', () => {
  it('reads "The sandbar shark, ..."', () => {
    expect(
      parseCommonName('The sandbar shark, also known as the brown shark, is a species.', 'Carcharhinus plumbeus'),
    ).toBe('Sandbar shark');
  });

  it('reads "<Sci>, the yellowmouth barracuda, ..."', () => {
    expect(
      parseCommonName(
        'Sphyraena viridensis, the yellowmouth barracuda or yellow barracuda, is a fish.',
        'Sphyraena viridensis',
      ),
    ).toBe('Yellowmouth barracuda');
  });

  it('reads "commonly known as ..."', () => {
    expect(
      parseCommonName('Posidonia oceanica, commonly known as Neptune grass, is a seagrass.', 'Posidonia oceanica'),
    ).toBe('Neptune grass');
  });

  it('refuses a generic word', () => {
    expect(parseCommonName('The species is found in the Atlantic.', 'X y')).toBeNull();
  });
});

describe('isTaxonSummary', () => {
  it('accepts a taxon by its short description', () => {
    expect(
      isTaxonSummary({ type: 'standard', description: 'Species of shark', extract: 'x' }, 'Carcharhinus plumbeus'),
    ).toBe(true);
  });

  it('accepts a page whose extract names the binomial', () => {
    expect(
      isTaxonSummary({ type: 'standard', extract: 'Abalistes stellatus is a triggerfish.' }, 'Abalistes stellatus'),
    ).toBe(true);
  });

  it('rejects disambiguation and non-taxon pages', () => {
    expect(isTaxonSummary({ type: 'disambiguation', extract: 'x' }, 'X y')).toBe(false);
    expect(
      isTaxonSummary({ type: 'standard', description: 'Village in Egypt', extract: 'A village.' }, 'X y'),
    ).toBe(false);
  });
});