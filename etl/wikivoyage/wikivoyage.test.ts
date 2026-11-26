import { describe, expect, it } from 'vitest';
import { parseDepth, parseListings, stripWikiMarkup } from './index';

describe('Wikivoyage listing parsing', () => {
  it('keeps a pipe inside a wiki link out of the field splitter', () => {
    const wikitext =
      '{{see|name=[[Diving Aliwal Shoal/Cathedral|Cathedral]]|lat=-30.25|long=30.75|content=Max depth: 30 m}}';
    const [listing] = parseListings(wikitext);
    expect(listing.name).toBe('Cathedral');
    expect(listing.content).toContain('Max depth: 30 m');
    expect(listing.name).not.toContain('[[');
  });

  it('still splits ordinary fields and nested templates', () => {
    const wikitext =
      '{{do|name=Ark Rock|lat=-34.1|long=18.4|content=Depth {{convert|30|m}}}}';
    const [listing] = parseListings(wikitext);
    expect(listing.name).toBe('Ark Rock');
    expect(listing.lat).toBe(-34.1);
  });

  it('drops listings without coordinates', () => {
    expect(parseListings('{{see|name=Somewhere|lat=|long=}}')).toHaveLength(0);
  });

  it('strips links and bold markup', () => {
    expect(stripWikiMarkup("'''Cathedral''' [[Diving Aliwal Shoal|Aliwal]]")).toBe('Cathedral Aliwal');
  });

  it('parses a depth range and a single max depth', () => {
    expect(parseDepth('Depth: 12 to 30 m')).toEqual({ min: 12, max: 30 });
    expect(parseDepth('Maximum depth 42 m')).toEqual({ min: null, max: 42 });
    expect(parseDepth('a nice reef')).toEqual({ min: null, max: null });
  });
});
