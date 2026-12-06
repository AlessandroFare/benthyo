import { describe, expect, it } from 'vitest';

import {
  creditLine,
  fileText,
  nameTokens,
  normaliseLicence,
  pickBest,
  scoreCandidate,
} from './lib.mjs';

const meta = (over = {}) => ({
  LicenseShortName: { value: 'CC BY-SA 3.0' },
  ObjectName: { value: '' },
  ImageDescription: { value: '' },
  Categories: { value: '' },
  Assessments: { value: '' },
  ...over,
});

const file = (title, over = {}, ext = {}) => ({
  title: `File:${title}`,
  mime: 'image/jpeg',
  width: 2400,
  height: 1600,
  extmetadata: meta(ext),
  ...over,
});

describe('normaliseLicence', () => {
  it('accepts the free licences and refuses NC/ND', () => {
    expect(normaliseLicence('CC BY-SA 4.0')).toBe('CC BY-SA 4.0');
    expect(normaliseLicence('CC BY 2.0')).toBe('CC BY 2.0');
    expect(normaliseLicence('CC0')).toBe('CC0');
    expect(normaliseLicence('Public domain')).toBe('PD');
    expect(normaliseLicence('CC BY-NC 4.0')).toBeNull();
    expect(normaliseLicence('CC BY-ND 4.0')).toBeNull();
    expect(normaliseLicence('All rights reserved')).toBeNull();
    expect(normaliseLicence('')).toBeNull();
  });
});

describe('nameTokens', () => {
  it('keeps the distinctive words of a site name', () => {
    expect(nameTokens('The Blue Hole')).toEqual(['blue', 'hole']);
    expect(nameTokens('Blue Hole Reef')).toEqual(['blue', 'hole']);
    expect(nameTokens('Dive Site Point')).toEqual([]);
    // A site type alone is not a name: a "wall" is not a distinctive word.
    expect(nameTokens('The Wall')).toEqual([]);
  });
});

describe('scoreCandidate', () => {
  const tokens = ['blue', 'hole'];

  it('scores a matching underwater photo highly', () => {
    const info = file('The Blue Hole.jpg', {}, {
      Categories: { value: 'Blue Hole (Red Sea)|Underwater photographs in Dahab' },
    });
    const scored = scoreCandidate(info, tokens, 0);
    expect(scored.score).toBeGreaterThanOrEqual(60);
    expect(scored.licence).toBe('CC BY-SA 3.0');
  });

  it('refuses junk, portraits and tiny files', () => {
    expect(scoreCandidate(file('Feral cat in Dahab.jpg'), tokens, 3)).toBeNull();
    expect(scoreCandidate(file('Blue Hole Memorial.jpg'), tokens, 4)).toBeNull();
    expect(
      scoreCandidate(file('Blue Hole.jpg', { width: 900, height: 600 }), tokens, 1),
    ).toBeNull();
    expect(
      scoreCandidate(file('Blue Hole.jpg', { width: 1600, height: 2400 }), tokens, 1),
    ).toBeNull();
  });

  it('refuses a non-free licence even when it matches', () => {
    const info = file('Blue Hole.jpg', {}, { LicenseShortName: { value: 'CC BY-NC 4.0' } });
    expect(scoreCandidate(info, tokens, 0)).toBeNull();
  });

  it('prefers the nearer file when both are otherwise equal', () => {
    const near = { score: scoreCandidate(file('Blue Hole.jpg'), tokens, 0).score, title: 'near' };
    const far = { score: scoreCandidate(file('Blue Hole.jpg'), tokens, 8).score, title: 'far' };
    expect(pickBest([far, near]).title).toBe('near');
  });

  it('refuses a nearby file that does not name the site', () => {
    const info = file('Felimare picta B147924.jpg', {}, {
      Categories: { value: 'Underwater photographs' },
    });
    // Proximity and an underwater category are not a picture of the site.
    expect(scoreCandidate(info, tokens, 2)).toBeNull();
  });

  it('needs every distinctive word, not just one', () => {
    const jellyfish = file('Catostylus mosaicus 262756553.jpg', {}, {
      Categories: { value: 'Underwater photographs' },
    });
    // "Blue Fish Wall": matching only "blue" is not the site.
    expect(scoreCandidate(jellyfish, ['blue', 'fish', 'wall'], 0)).toBeNull();
    const railway = file('Glenelg Railway Co. at St Leonards, 1881.jpg', {}, {
      Categories: { value: 'Rail transport in South Australia' },
    });
    expect(scoreCandidate(railway, ['adelaide', 'scuba'], 0)).toBeNull();
  });

  it('refuses everything when the name has no distinctive word', () => {
    const info = file('Dive site.jpg', {}, {
      Categories: { value: 'Underwater photographs' },
    });
    // "The Wall" would otherwise match any wall in a description.
    expect(scoreCandidate(info, [], 0)).toBeNull();
  });
});

describe('creditLine', () => {
  it('names the author and the licence', () => {
    expect(creditLine('<a href="#">Matt Kieffer</a> from London', 'CC BY-SA 2.0')).toBe(
      'Matt Kieffer from London · CC BY-SA 2.0 · Wikimedia Commons',
    );
    expect(creditLine('', 'CC0')).toBe('Wikimedia Commons · CC0 · Wikimedia Commons');
  });

  it('cuts the permission paragraph and caps the length', () => {
    const credit = creditLine(
      'Enrique Íñiguez Rodríguez ( Qoan ) Credit information This work was created by Enrique',
      'CC BY-SA 4.0',
    );
    expect(credit).toBe(
      'Enrique Íñiguez Rodríguez ( Qoan ) · CC BY-SA 4.0 · Wikimedia Commons',
    );
    const long = creditLine('A'.repeat(120), 'CC BY 4.0');
    expect(long.startsWith('A'.repeat(67) + '…')).toBe(true);
  });
});

describe('fileText', () => {
  it('joins the title, object name and description', () => {
    expect(
      fileText(file('Torpedo.jpg', {}, { ObjectName: { value: 'Torpedo panthera' } })),
    ).toBe('Torpedo.jpg Torpedo panthera');
  });
});
