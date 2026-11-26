import { describe, expect, it } from 'vitest';
import { parseCountryCodes, parseKml, typeFromStyle } from './index';

describe('ScubaBoard KML parsing', () => {
  it('reads a placemark into name, type and coordinates', () => {
    const kml = `<kml><Document><Placemark><name>Punta Salippi</name>
      <styleUrl>#style-reef</styleUrl><Point><coordinates>8.208632,40.990653,0</coordinates></Point>
      </Placemark></Document></kml>`;
    expect(parseKml(kml, 'IT')).toEqual([
      { name: 'Punta Salippi', type: 'reef', lat: 40.990653, lng: 8.208632, iso: 'IT' },
    ]);
  });

  it('decodes entities and drops placemarks without coordinates', () => {
    const kml = `<Placemark><name>Joe&#039;s &amp; Mary</name><styleUrl>#style-wreck</styleUrl>
      <Point><coordinates>1.5,2.5</coordinates></Point></Placemark>
      <Placemark><name>No Point</name></Placemark>`;
    expect(parseKml(kml, 'US')).toEqual([
      { name: "Joe's & Mary", type: 'wreck', lat: 2.5, lng: 1.5, iso: 'US' },
    ]);
  });

  it('maps style names onto our site types', () => {
    expect(typeFromStyle('style-wreck')).toBe('wreck');
    expect(typeFromStyle('style-cave')).toBe('cave');
    expect(typeFromStyle('style-pinnacle')).toBe('pinnacle');
    expect(typeFromStyle('style-wall')).toBe('wall');
    expect(typeFromStyle('style-thing')).toBe('other');
    expect(typeFromStyle(undefined)).toBe('other');
  });
});

describe('ScubaBoard country picker', () => {
  it('reads the ISO codes from the dsCountry select', () => {
    const html = `<select id="dsCountry"><option value="0">country</option>
      <option value="IT">Italy</option><option value="GR">Greece</option><option value="OO">Other</option></select>`;
    expect(parseCountryCodes(html)).toEqual(['IT', 'GR', 'OO']);
  });
});
