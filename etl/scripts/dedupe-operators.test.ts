import { describe, expect, it } from 'vitest';
import { planOperatorMerges, type OperatorCandidate } from './dedupe-operators';

const op = (over: Partial<OperatorCandidate>): OperatorCandidate => ({
  id: 'id',
  name: 'Dive Center',
  country_code: 'IT',
  lat: 43.7,
  lng: 7.3,
  website: null,
  email: null,
  phone: null,
  address: null,
  description: null,
  source: 'openstreetmap',
  created_at: '2026-01-01T00:00:00Z',
  metadata: null,
  ...over,
});

describe('planOperatorMerges', () => {
  it('collapses two rows of the same business and copies the empty contact fields', () => {
    const plans = planOperatorMerges([
      op({ id: 'a', website: 'https://a.example' }),
      op({ id: 'b', lat: 43.70005, address: 'Via del Porto 1', metadata: { google_maps_url: 'https://maps/x' } }),
    ]);
    expect(plans).toHaveLength(1);
    expect(plans[0].keep.id).toBe('a');
    expect(plans[0].drop.map((d) => d.id)).toEqual(['b']);
    expect(plans[0].patch).toMatchObject({
      address: 'Via del Porto 1',
      metadata: { google_maps_url: 'https://maps/x' },
    });
  });

  it('never merges two rows further apart than the radius', () => {
    expect(planOperatorMerges([op({ id: 'a' }), op({ id: 'b', lat: 43.702 })])).toHaveLength(0);
  });

  it('never merges two rows in different countries or with different names', () => {
    expect(planOperatorMerges([op({ id: 'a' }), op({ id: 'b', country_code: 'FR' })])).toHaveLength(0);
    expect(planOperatorMerges([op({ id: 'a' }), op({ id: 'b', name: 'Other Divers' })])).toHaveLength(0);
  });

  it('ignores accents and punctuation when comparing names', () => {
    const plans = planOperatorMerges([
      op({ id: 'a', name: 'Ulysse Plongée' }),
      op({ id: 'b', name: 'ULYSSE PLONGEE' }),
    ]);
    expect(plans).toHaveLength(1);
  });
});