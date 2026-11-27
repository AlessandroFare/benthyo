import { describe, expect, it } from 'vitest';

import { buildWormsRow, type WormsCurrent } from './index';

const current: WormsCurrent = {
  scientific_name: 'Thunnus albacares',
  kingdom: null,
  phylum: null,
  class_name: null,
  order_name: null,
  family: null,
  genus: null,
  common_name: null,
  common_name_it: null,
  common_name_es: null,
  metadata: null,
};

const record = {
  AphiaID: 127027,
  scientificname: 'Thunnus albacares',
  kingdom: 'Animalia',
  phylum: 'Chordata',
  class: 'Actinopteri',
  order: 'Scombriformes',
  family: 'Scombridae',
  genus: 'Thunnus',
  status: 'accepted',
};

describe('buildWormsRow', () => {
  it('fills taxonomy and names from WoRMS when the row is empty', () => {
    const row = buildWormsRow(current, record, [
      { vernacular: 'Yellowfin Tuna', language_code: 'eng' },
      { vernacular: 'Tonno pinna gialla', language_code: 'ita' },
    ]);
    expect(row.worms_id).toBe(127027);
    expect(row.family).toBe('Scombridae');
    expect(row.common_name).toBe('Yellowfin Tuna');
    expect(row.common_name_it).toBe('Tonno pinna gialla');
  });

  it('never blanks an existing common name when WoRMS has no vernacular', () => {
    const row = buildWormsRow(
      { ...current, common_name: 'Yellowfin Tuna', common_name_es: 'Atún aleta amarilla' },
      record,
      [],
    );
    expect(row.common_name).toBe('Yellowfin Tuna');
    expect(row.common_name_es).toBe('Atún aleta amarilla');
    expect(row.common_name_it).toBeNull();
  });

  it('keeps the taxonomy we already had where WoRMS omits a rank', () => {
    const { phylum: _phylum, ...partial } = record;
    const row = buildWormsRow({ ...current, phylum: 'Chordata' }, partial, []);
    expect(row.phylum).toBe('Chordata');
  });

  it('merges metadata instead of replacing it', () => {
    const row = buildWormsRow(
      { ...current, metadata: { source: 'gbif', species_csv: { at: 'x' } } },
      record,
      [],
    );
    const meta = row.metadata as Record<string, unknown>;
    expect(meta.source).toBe('gbif');
    expect(meta.species_csv).toEqual({ at: 'x' });
    expect(meta.worms).toMatchObject({ aphia_id: 127027 });
  });
});