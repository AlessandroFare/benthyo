import { describe, expect, it } from 'vitest';

import { buildUpdate, FIELDS, parseCsv, sanitizeField, toCsv } from './index';

const field = (column: string) => FIELDS.find((f) => f.column === column)!;

describe('parseCsv / toCsv', () => {
  it('round-trips commas, quotes and newlines', () => {
    const rows = [
      ['id', 'description'],
      ['a', 'has, a comma'],
      ['b', 'says "hi"'],
      ['c', 'line one\nline two'],
      ['d', ''],
    ];
    expect(parseCsv(toCsv(rows))).toEqual(rows);
  });

  it('reads CRLF and a BOM, and ignores a trailing newline', () => {
    expect(parseCsv('\ufeffa,b\r\n1,2\r\n')).toEqual([
      ['a', 'b'],
      ['1', '2'],
    ]);
  });

  it('handles a lone CR as a row break', () => {
    expect(parseCsv('a\rb')).toEqual([['a'], ['b']]);
  });
});

describe('sanitizeField', () => {
  it('collapses whitespace in names but keeps description newlines', () => {
    expect(sanitizeField(field('common_name'), '  Blue   Tang ')).toBe('Blue Tang');
    expect(sanitizeField(field('description'), 'one\ntwo')).toBe('one\ntwo');
  });

  it('rejects implausible numbers and accepts plausible ones', () => {
    expect(sanitizeField(field('max_depth_m'), '40')).toBe(40);
    expect(sanitizeField(field('max_depth_m'), '-3')).toBeNull();
    expect(sanitizeField(field('max_depth_m'), 'abc')).toBeNull();
    expect(sanitizeField(field('typical_length_cm'), '99999')).toBeNull();
  });

  it('only accepts IUCN codes in the enum', () => {
    expect(sanitizeField(field('conservation_status'), 'vu')).toBe('VU');
    expect(sanitizeField(field('conservation_status'), 'endangered')).toBeNull();
  });
});

describe('buildUpdate', () => {
  it('fills only the empty columns', () => {
    const current = { common_name: 'Blue Tang', min_depth_m: null, conservation_status: null };
    const update = buildUpdate(current, {
      common_name: 'WRONG overwrite',
      min_depth_m: '2',
      conservation_status: 'LC',
    });
    expect(update).toEqual({ min_depth_m: 2, conservation_status: 'LC' });
  });

  it('drops a reversed depth range instead of storing a lie', () => {
    const update = buildUpdate({}, { min_depth_m: '60', max_depth_m: '10' });
    expect(update).toEqual({});
  });

  it('returns nothing when the row is already complete', () => {
    expect(buildUpdate({ common_name: 'X' }, { common_name: 'Y' })).toEqual({});
  });
});
