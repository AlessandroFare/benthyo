import { describe, expect, it } from 'vitest';

import { attention, renderReport, type ReportData } from './weekly-report-lib';

const base: ReportData = {
  generatedAt: '2026-12-06T06:00:00.000Z',
  sites: 36692,
  wrecks: 13418,
  sightings: 179973,
  unmatched: 111151,
  bySource: [
    { source: 'gbif', total: 150000, lastSeven: 1200 },
    { source: 'obis', total: 20000, lastSeven: 0 },
  ],
  statsPairs: 19744,
  descriptions: 3506,
  briefings: 0,
  climateRows: 1416,
  species: 4771,
  speciesWithPhoto: 4200,
};

describe('renderReport', () => {
  it('carries the headline counts and the import volume table', () => {
    const md = renderReport(base);
    expect(md).toContain('## ETL weekly report — 2026-12-06');
    expect(md).toContain('| Sightings | 179,973 |');
    expect(md).toContain('| gbif | 150,000 | 1,200 |');
    expect(md).toContain('61.8%');
  });

  it('prints n/a instead of inventing a count', () => {
    const md = renderReport({ ...base, sightings: null, unmatched: null });
    expect(md).toContain('| Sightings | n/a |');
    expect(md).toContain('n/a (n/a)');
  });
});

describe('attention', () => {
  it('names a source that stopped importing', () => {
    expect(attention(base)).toEqual(
      expect.arrayContaining(['`obis` imported nothing in the last seven days.']),
    );
  });

  it('is empty when every area is healthy', () => {
    const healthy: ReportData = {
      ...base,
      unmatched: 0,
      descriptions: 36692,
      bySource: base.bySource.map((s) => ({ ...s, lastSeven: 10 })),
      speciesWithPhoto: 3000,
    };
    expect(attention(healthy)).toEqual([]);
  });
});