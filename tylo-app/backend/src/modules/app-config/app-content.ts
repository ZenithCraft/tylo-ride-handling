/**
 * Content the pre-registration app renders but does not own.
 *
 * It lives on the server rather than in the app because a mobile release
 * takes a store review cycle — days, and Apple can reject it. A membership
 * price or an eligibility rule that turns out to be wrong should be a backend
 * deploy, not a resubmission.
 *
 * It is a typed constant rather than a table on purpose: Phase 2 makes
 * membership pricing per-city and admin-editable, and inventing that schema
 * here would be throwaway work. This is the smallest thing that removes the
 * store-release dependency.
 */

export interface MembershipPlan {
  code: 'weekly' | 'monthly' | 'premium';
  name: string;
  priceCents: number;
  interval: 'week' | 'month';
  highlights: string[];
  /** Rendered as the recommended tier in the app. */
  featured: boolean;
}

export const MEMBERSHIP_PLANS: MembershipPlan[] = [
  {
    code: 'weekly',
    name: 'Weekly',
    priceCents: 3900,
    interval: 'week',
    highlights: ['Keep 100% of every fare', 'Cancel any week', 'Weekly payouts'],
    featured: false,
  },
  {
    code: 'monthly',
    name: 'Monthly',
    priceCents: 11900,
    interval: 'month',
    highlights: [
      'Keep 100% of every fare',
      'Cheaper than paying weekly',
      'Weekly payouts',
    ],
    featured: true,
  },
  {
    code: 'premium',
    name: 'Premium',
    priceCents: 17900,
    interval: 'month',
    highlights: [
      'Keep 100% of every fare',
      'Personal Driver bookings',
      'Instant Cashout',
      'Priority support',
    ],
    featured: false,
  },
];

export interface Requirement {
  title: string;
  detail: string;
}

/**
 * Shown before sign-up so a driver who cannot qualify finds out in ten
 * seconds instead of after uploading three documents — which also saves the
 * review effort of rejecting them later.
 */
export const DRIVER_REQUIREMENTS: Requirement[] = [
  { title: 'At least 21 years old', detail: 'Required to drive on the TYLO platform.' },
  {
    title: 'Valid US driving licence',
    detail: 'Held for at least one year, and not expiring within 30 days.',
  },
  {
    title: 'A car from 2005 or newer',
    detail: 'Four doors, in good condition, and it must pass inspection at launch.',
  },
  {
    title: 'Current insurance and registration',
    detail: 'Both in your name, or with you listed as a covered driver.',
  },
  {
    title: 'Background check',
    detail: 'Run before launch. Nothing to do now — we will guide you through it.',
  },
];

/**
 * The commission a driver keeps on a typical competitor, used by the earnings
 * comparison. Server-side so the claim can be corrected without a release —
 * it is a marketing statement and needs to stay defensible.
 */
export const COMPARISON = {
  competitorCommissionRate: 0.25,
  defaultTripsPerWeek: 40,
  defaultAverageFareCents: 1800,
};

/**
 * Destinations for the legal and support entries in the account menu.
 *
 * Apple rejects an app whose privacy-policy link goes nowhere, and on a thin
 * app reviewers tap every row. Served rather than hardcoded for the same reason
 * as everything else here: counsel revises these documents on their own
 * schedule, and a URL change should not need a store review.
 *
 * Override per environment with LEGAL_PRIVACY_URL / LEGAL_TERMS_URL /
 * SUPPORT_URL / SUPPORT_EMAIL.
 */
export const LEGAL = {
  privacyUrl: process.env.LEGAL_PRIVACY_URL ?? 'https://tylo.app/privacy',
  termsUrl: process.env.LEGAL_TERMS_URL ?? 'https://tylo.app/terms',
  supportUrl: process.env.SUPPORT_URL ?? 'https://tylo.app/support',
  supportEmail: process.env.SUPPORT_EMAIL ?? 'support@tylo.app',

  /**
   * Where the forced-update screen sends the driver.
   *
   * A single URL that redirects on user agent, rather than two store links:
   * the App Store id does not exist until the first submission is accepted,
   * and the update wall has to work before then. Override once both listings
   * are live if a direct link is preferred.
   */
  updateUrl: process.env.APP_UPDATE_URL ?? 'https://tylo.app/app',
};
