import { describe, expect, it } from 'vitest';

import {
  isUsable,
  monthForDay,
  parseCsv,
  pickMonthly,
  queryUrl,
  summarise,
} from './lib.mjs';

const header = 'dayOfYear,latitude,longitude,mean_sst\ncount,degrees_north,degrees_east,degree_C\n';

describe('queryUrl', () => {
  it('asks for twelve mid-month samples in a small window', () => {
    const url = queryUrl(28.5721, 34.5364, 0.03);
    expect(url).toContain('mean_sst%5B(15):31:(356)%5D');
    expect(url).toContain('%5B(28.54):1:(28.60)%5D');
    expect(url).toContain('%5B(34.51):1:(34.57)%5D');
  });

  it('clamps a site at the edge of the grid', () => {
    const url = queryUrl(90, 180, 0.03);
    expect(url).toContain('%5B(89.87):1:(89.90)%5D');
    expect(url).toContain('%5B(179.97):1:(180.00)%5D');
  });
});

describe('parseCsv', () => {
  it('keeps a value and marks NaN as missing', () => {
    const cells = parseCsv(
      header + '15,28.55,34.53,22.375\n15,28.56,34.53,NaN\n',
    );
    expect(cells).toHaveLength(2);
    expect(cells[0]).toMatchObject({ day: 15, value: 22.375 });
    expect(cells[1].value).toBeNull();
  });

  it('surfaces an ERDDAP JSON error instead of returning no rows', () => {
    expect(() => parseCsv('{"code":404,"message":"no matching results"}')).toThrow(
      /no matching results/,
    );
  });
});

describe('pickMonthly', () => {
  it('takes the nearest water cell for each month', () => {
    const cells = [];
    for (const day of [15, 46, 77, 108, 139, 170, 201, 232, 263, 294, 325, 356]) {
      cells.push({ day, lat: 28.56, lon: 34.54, value: null });
      cells.push({ day, lat: 28.57, lon: 34.53, value: day / 10 });
    }
    const months = pickMonthly(cells, 28.56, 34.54);
    expect(months).toHaveLength(12);
    expect(months[0]).toEqual({ month: 1, meanSstC: 1.5 });
    expect(months[11]).toEqual({ month: 12, meanSstC: 35.6 });
  });

  it('drops a month with no valid cell', () => {
    const cells = [
      { day: 15, lat: 28.57, lon: 34.53, value: null },
      { day: 46, lat: 28.57, lon: 34.53, value: 20 },
    ];
    expect(pickMonthly(cells, 28.57, 34.53).map((m) => m.month)).toEqual([2]);
  });
});

describe('monthForDay', () => {
  it('maps mid-month samples to their month', () => {
    expect(monthForDay(15)).toBe(1);
    expect(monthForDay(170)).toBe(6);
    expect(monthForDay(356)).toBe(12);
  });
});

describe('isUsable / summarise', () => {
  const months = [
    { month: 1, meanSstC: 18.2 },
    { month: 8, meanSstC: 27.4 },
    { month: 12, meanSstC: 20.1 },
  ];

  it('needs ten months by default', () => {
    expect(isUsable(months)).toBe(false);
    expect(isUsable([...months, ...months, ...months, months[0]])).toBe(true);
  });

  it('finds the warmest and coldest month', () => {
    expect(summarise(months)).toMatchObject({
      warmest: { month: 8, meanSstC: 27.4 },
      coldest: { month: 1, meanSstC: 18.2 },
    });
  });
});
