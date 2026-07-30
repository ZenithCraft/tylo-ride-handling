import React from 'react';
import { StyleSheet, View } from 'react-native';

import { Text } from './Text';
import { useTheme } from './theme';

export type BadgeTone = 'neutral' | 'brand' | 'success' | 'warning' | 'danger';

export interface BadgeProps {
  label: string;
  tone?: BadgeTone;
}

/** Status pill — the pattern used by the `Verification` screen's state chips. */
export function Badge({ label, tone = 'neutral' }: BadgeProps) {
  const t = useTheme();

  const tones: Record<BadgeTone, { bg: string; fg: string }> = {
    neutral: { bg: t.palette.neutral['00'], fg: t.colour.text.secondary },
    brand: { bg: t.colour.brand.subtle, fg: t.colour.brand.default },
    success: { bg: t.palette.success['200'], fg: t.palette.success['800'] },
    warning: { bg: t.palette.warning['25'], fg: t.palette.warning['800'] },
    danger: { bg: t.palette.error['25'], fg: t.palette.error['800'] },
  };

  const v = tones[tone];

  return (
    <View
      style={StyleSheet.flatten([
        styles.badge,
        {
          backgroundColor: v.bg,
          borderRadius: t.radius.pilled,
          paddingHorizontal: t.spacing['2xs'],
        },
      ])}
    >
      <Text variant="caption" style={{ color: v.fg, fontWeight: '600' }}>
        {label}
      </Text>
    </View>
  );
}

const styles = StyleSheet.create({
  badge: { alignSelf: 'flex-start', paddingVertical: 4 },
});
