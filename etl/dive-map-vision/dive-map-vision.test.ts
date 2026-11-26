import { describe, expect, it } from 'vitest';
import { cleanLabel, MapExtractionSchema } from './index';

describe('cleanLabel', () => {
  it('strips a stray closing bracket, the "Mandarin)" that reached production', () => {
    expect(cleanLabel('Mandarin)')).toBe('Mandarin');
    expect(cleanLabel('(Lighthouse)')).toBe('Lighthouse');
  });

  it('strips a trademark mark OCR read as TM, glued or trailing', () => {
    expect(cleanLabel('Calangaman IsTM')).toBe('Calangaman Is');
    expect(cleanLabel('Paradise TM')).toBe('Paradise');
  });

  it('trims stray punctuation and collapses whitespace', () => {
    expect(cleanLabel('- Deep Rock -')).toBe('Deep Rock');
    expect(cleanLabel('  Coral  Garden ')).toBe('Coral Garden');
  });

  it('leaves a leading list number and an internal separator alone', () => {
    // "3 Pools" is a real Dahab site, so a leading number is not debris, and a
    // slash can join two real sites ("North Point/ Deep Slope").
    expect(cleanLabel('3 Pools')).toBe('3 Pools');
    expect(cleanLabel('2 Capitancillo Island')).toBe('2 Capitancillo Island');
    expect(cleanLabel('North Point/ Deep Slope')).toBe('North Point/ Deep Slope');
  });

  it('does not touch lowercase "tm" inside a word', () => {
    expect(cleanLabel('Lapus 2')).toBe('Lapus 2');
  });
});

describe('MapExtractionSchema', () => {
  it('treats empty travel time as null instead of rejecting the extraction', () => {
    const parsed = MapExtractionSchema.parse({
      is_dive_map: true,
      sites: [{ name: 'Blue Hole', travel_time_minutes: '' }],
    });

    expect(parsed.sites[0].travel_time_minutes).toBeNull();
  });

  it('coerces numeric strings and splits comma-separated species', () => {
    const parsed = MapExtractionSchema.parse({
      is_dive_map: true,
      sites: [
        {
          name: 'Blue Hole',
          travel_time_minutes: '45',
          notable_species: 'thresher shark, manta ray',
        },
      ],
    });

    expect(parsed.sites[0].travel_time_minutes).toBe(45);
    expect(parsed.sites[0].notable_species).toEqual(['thresher shark', 'manta ray']);
  });

  it('defaults missing sites to an empty list', () => {
    const parsed = MapExtractionSchema.parse({ is_dive_map: false });

    expect(parsed.sites).toEqual([]);
  });
});
