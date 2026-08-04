import { COMPARISON, DRIVER_REQUIREMENTS, MEMBERSHIP_PLANS } from './app-content';

describe('app content', () => {
  // These prices are contractual — SOW v3 §3 fixes the three tiers. A typo
  // here reaches every driver deciding whether TYLO is worth signing up for.
  it('matches the membership pricing in the SOW', () => {
    expect(
      MEMBERSHIP_PLANS.map((p) => [p.code, p.priceCents, p.interval]),
    ).toEqual([
      ['weekly', 3900, 'week'],
      ['monthly', 11900, 'month'],
      ['premium', 17900, 'month'],
    ]);
  });

  it('recommends exactly one plan', () => {
    expect(MEMBERSHIP_PLANS.filter((p) => p.featured)).toHaveLength(1);
  });

  it('leads every plan with the driver-first promise', () => {
    for (const plan of MEMBERSHIP_PLANS) {
      expect(plan.highlights[0]).toBe('Keep 100% of every fare');
    }
  });

  it('states the requirements a driver is screened on', () => {
    expect(DRIVER_REQUIREMENTS.length).toBeGreaterThanOrEqual(5);
    for (const r of DRIVER_REQUIREMENTS) {
      expect(r.title.length).toBeGreaterThan(0);
      expect(r.detail.length).toBeGreaterThan(0);
    }
  });

  // A marketing claim that has to stay defensible.
  it('keeps the comparison rate plausible', () => {
    expect(COMPARISON.competitorCommissionRate).toBeGreaterThan(0);
    expect(COMPARISON.competitorCommissionRate).toBeLessThan(0.5);
  });
});
