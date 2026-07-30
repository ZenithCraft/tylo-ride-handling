import React from 'react';
import { Text as RNText, StyleSheet, type TextProps as RNTextProps } from 'react-native';

import { useTheme } from './theme';

export type TextVariant =
  | 'display'
  | 'title'
  | 'heading'
  | 'body'
  | 'bodyStrong'
  | 'label'
  | 'caption';

export type TextTone = 'primary' | 'secondary' | 'tertiary' | 'inverse' | 'brand' | 'danger';

export interface TextProps extends RNTextProps {
  variant?: TextVariant;
  tone?: TextTone;
  align?: 'auto' | 'left' | 'right' | 'center';
}

/**
 * The single text primitive.
 *
 * Baloo Bhai 2 carries display/title sizes and Montserrat everything else,
 * matching how the two families divide across the 168 named text styles in
 * the design file. Nothing outside this component should name a font.
 */
export function Text({
  variant = 'body',
  tone = 'primary',
  align,
  style,
  ...rest
}: TextProps) {
  const t = useTheme();

  const variants: Record<TextVariant, { fontSize: number; fontFamily: string; fontWeight: '400' | '500' | '600' | '700'; lineHeight: number }> = {
    display: { fontSize: t.font.size['4xl'], fontFamily: t.font.display, fontWeight: '700', lineHeight: t.font.size['4xl'] * 1.2 },
    title: { fontSize: t.font.size['2xl'], fontFamily: t.font.display, fontWeight: '700', lineHeight: t.font.size['2xl'] * 1.25 },
    heading: { fontSize: t.font.size.lg, fontFamily: t.font.display, fontWeight: '600', lineHeight: t.font.size.lg * 1.3 },
    body: { fontSize: t.font.size.md, fontFamily: t.font.body, fontWeight: '400', lineHeight: t.font.size.md * 1.5 },
    bodyStrong: { fontSize: t.font.size.md, fontFamily: t.font.body, fontWeight: '600', lineHeight: t.font.size.md * 1.5 },
    label: { fontSize: t.font.size.sm, fontFamily: t.font.body, fontWeight: '500', lineHeight: t.font.size.sm * 1.4 },
    caption: { fontSize: t.font.size.xs, fontFamily: t.font.body, fontWeight: '400', lineHeight: t.font.size.xs * 1.4 },
  };

  const tones: Record<TextTone, string> = {
    primary: t.colour.text.primary,
    secondary: t.colour.text.secondary,
    tertiary: t.colour.text.tertiary,
    inverse: t.colour.text.inverse,
    brand: t.colour.text.brand,
    danger: t.colour.text.danger,
  };

  return (
    <RNText
      style={StyleSheet.flatten([variants[variant], { color: tones[tone] }, align ? { textAlign: align } : null, style])}
      {...rest}
    />
  );
}
