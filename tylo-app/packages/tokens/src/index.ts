/**
 * TYLO design tokens.
 *
 * Everything under `generated/` is extracted from `Tylo App Design.fig` and
 * must not be hand-edited — run `npm run extract` instead. This file adds the
 * semantic layer on top: the raw palette says what colours exist, `semantic`
 * says what they mean, so a component references `semantic.text.primary`
 * rather than `colors.neutral[1000]` and a palette change lands in one place.
 */
export * from './generated';

import { colors } from './generated/colors';
import { fontFamilies, fontSizes } from './generated/typography';
import { radius, spacing, strokes } from './generated/layout';

export const semantic = {
  brand: {
    /** The TYLO purple. Primary actions, active states, the route line. */
    default: colors.primary.base,
    pressed: colors.primary[700],
    disabled: colors.primary[100],
    subtle: colors.primary[25],
  },
  text: {
    primary: colors.neutral[1000],
    secondary: colors.neutral[600],
    tertiary: colors.neutral[400],
    inverse: colors.white,
    brand: colors.primary.base,
    danger: colors.error[500],
  },
  surface: {
    /** App background — not pure white; cards sit on top of it. */
    background: colors.neutral['00'],
    card: colors.white,
    raised: colors.white,
    overlay: colors.neutral[1000],
  },
  border: {
    default: strokes.baseColor,
    strong: colors.neutral[100],
    focus: colors.primary.base,
    danger: colors.error[400],
  },
  status: {
    success: colors.success[400],
    warning: colors.warning[500],
    danger: colors.error[400],
    info: colors.primary[500],
  },
  /** Document / application review states, used by the pre-registration app. */
  documentStatus: {
    missing: colors.neutral[300],
    uploaded: colors.primary[400],
    approved: colors.success[400],
    rejected: colors.error[400],
  },
} as const;

/**
 * Type scale shortcuts. Baloo Bhai 2 is the display face, Montserrat carries
 * body copy and UI labels — matching how the two families are used across the
 * 168 named text styles.
 */
export const type = {
  display: fontFamilies.primaryFont,
  body: fontFamilies.secondaryFont,
  size: fontSizes,
} as const;

export const layout = { spacing, radius, strokes } as const;

export type ColorToken = typeof colors;
export type SemanticToken = typeof semantic;
export type SpacingKey = keyof typeof spacing;
export type RadiusKey = keyof typeof radius;
