import { describe, expect, it } from 'vitest';
import { cleanLabel, MapExtractionSchema, aggregateVotes, isTokenSubsequence } from './index';
import { isPlausibleMapLabel } from '../shared/ocr-map';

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

  it('leaves a numbered one-word site alone but strips a map index', () => {
    // "3 Pools" is a real Dahab site, so a lone leading number stays; a number
    // in front of a full name is the map's index. A slash joins two sites.
    expect(cleanLabel('3 Pools')).toBe('3 Pools');
    expect(cleanLabel('2 Buttons')).toBe('2 Buttons');
    expect(cleanLabel('2 Capitancillo Island')).toBe('Capitancillo Island');
    expect(cleanLabel('North Point/ Deep Slope')).toBe('North Point/ Deep Slope');
  });

  it('does not touch lowercase "tm" inside a word', () => {
    expect(cleanLabel('Lapus 2')).toBe('Lapus 2');
  });

  it("strips a map's index number but keeps a numbered real site", () => {
    expect(cleanLabel('48- Jeannie\u2019s Glory')).toBe("Jeannie's Glory");
    expect(cleanLabel('10. La Dania\u2019s Leap')).toBe("La Dania's Leap");
    expect(cleanLabel('2 Buttons')).toBe('2 Buttons');
  });

  it('strips the legend code printed beside every label', () => {
    expect(cleanLabel('59 Sweet Dreams S')).toBe('Sweet Dreams');
    expect(cleanLabel('25 Small Wall Bs')).toBe('Small Wall');
    expect(cleanLabel('1000 Steps Bss')).toBe('1000 Steps');
    expect(cleanLabel("Petrie's Pillar Bss")).toBe("Petrie's Pillar");
    expect(cleanLabel("B Ebo'sreef B")).toBe("Ebo'sreef");
    expect(cleanLabel('A Napoleon Reef')).toBe('Napoleon Reef');
    expect(cleanLabel('I N Forest Bs')).toBe('Forest');
  });

  it('strips a comma-separated map index', () => {
    expect(cleanLabel("29, Buddy's Reef")).toBe("Buddy's Reef");
  });

  it('cuts an annotation OCR left open', () => {
    expect(cleanLabel('Cantarel (eagle Ray Wall')).toBe('Cantarel');
    expect(cleanLabel("Corporal Meiss (north Belnem")).toBe('Corporal Meiss');
  });

  it('folds a spaced dash', () => {
    expect(cleanLabel('Lapus - Lapus')).toBe('Lapus Lapus');
  });
});

describe('isPlausibleMapLabel', () => {
  it('rejects sentence fragments OCR crosses the page with', () => {
    expect(isPlausibleMapLabel('Lots Of')).toBe(false);
    expect(isPlausibleMapLabel('Then Sl')).toBe(false);
  });

  it('rejects a one-word fragment but keeps a real one-word site', () => {
    expect(isPlausibleMapLabel('Gas')).toBe(false);
    expect(isPlausibleMapLabel('Dat')).toBe(false);
    expect(isPlausibleMapLabel('Twins')).toBe(true);
    expect(isPlausibleMapLabel('Galapagos')).toBe(true);
  });

  it('keeps real multi-word names', () => {
    expect(isPlausibleMapLabel('Monad Shoal')).toBe(true);
    expect(isPlausibleMapLabel('Gato Island')).toBe(true);
    expect(isPlausibleMapLabel('Blue Hole')).toBe(true);
  });

  it('rejects a map index glued to a cut-off label or a bare leading zero', () => {
    expect(isPlausibleMapLabel('46 Sme')).toBe(false);
    expect(isPlausibleMapLabel('15 Mic')).toBe(false);
    expect(isPlausibleMapLabel('20 Pan')).toBe(false);
    expect(isPlausibleMapLabel('0 Shoal')).toBe(false);
    // Real numbered sites keep a full word.
    expect(isPlausibleMapLabel('3 Pools')).toBe(true);
    expect(isPlausibleMapLabel('1000 Steps')).toBe(true);
    expect(isPlausibleMapLabel('2 Buttons')).toBe(true);
  });

  it('rejects a duration OCR wrapped in stray brackets', () => {
    expect(isPlausibleMapLabel('120 MIN.)')).toBe(false);
    expect(isPlausibleMapLabel('MIN.)')).toBe(false);
    expect(isPlausibleMapLabel('20 pan.)')).toBe(false);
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

describe('aggregateVotes', () => {
  const image = (imageUrl: string) => ({
    imageUrl,
    sourceUrl: `${imageUrl}#page`,
    title: imageUrl,
    width: 1200,
    height: 900,
    provider: 'duckduckgo' as const,
  });
  const extraction = (...names: string[]) => ({
    is_dive_map: true,
    sites: names.map((name) => ({ name })),
  });

  it('counts an image once per site even when two destinations return it', () => {
    // The same Palau map is the top result for Peleliu and for Rock Islands.
    const voted = aggregateVotes([
      { extraction: extraction('Ort German Channel', 'Blue Corner'), image: image('palau.jpg') },
      { extraction: extraction('Ort German Channel', 'Blue Corner'), image: image('palau.jpg') },
    ]);

    const channel = voted.find((s) => s.key.includes('german'));
    expect(channel?.votes).toBe(1);
  });

  it('still counts two genuinely different images as two votes', () => {
    const voted = aggregateVotes([
      { extraction: extraction('Blue Corner'), image: image('palau-a.jpg') },
      { extraction: extraction('Blue Corner'), image: image('palau-b.jpg') },
    ]);

    expect(voted.find((s) => s.key === 'blue corner')?.votes).toBe(2);
  });
});

describe('isTokenSubsequence (normaliser may only delete words)', () => {
  it('accepts a clean label produced by deleting map furniture', () => {
    expect(isTokenSubsequence('German Channel', 'Ort German Channel')).toBe(true);
    expect(isTokenSubsequence('Ulong Channel', 'Ulong Channel Ve')).toBe(true);
    expect(isTokenSubsequence('Blue Corner', 'Blue Corner 9')).toBe(true);
    expect(isTokenSubsequence('Big Drop-Off', 'Big Drop-Off Ie')).toBe(true);
  });

  it('rejects an invented or substituted word', () => {
    // Jellyfish is not obtainable from Dellyfish by deletion alone.
    expect(isTokenSubsequence('Jellyfish Lake', 'Dellyfish Lake')).toBe(false);
    expect(isTokenSubsequence('Blue Hole', 'Blue Corner')).toBe(false);
  });

  it('rejects a reordered label', () => {
    expect(isTokenSubsequence('Channel German', 'Ort German Channel')).toBe(false);
  });
});
