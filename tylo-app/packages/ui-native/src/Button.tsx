import React from 'react';
import {
  ActivityIndicator,
  Pressable,
  StyleSheet,
  View,
  type PressableProps,
  type ViewStyle,
} from 'react-native';

import { Text } from './Text';
import { useTheme } from './theme';

export type ButtonVariant = 'primary' | 'secondary' | 'tertiary' | 'danger';
export type ButtonSize = 'sm' | 'md' | 'lg';

export interface ButtonProps extends Omit<PressableProps, 'style' | 'children'> {
  label: string;
  variant?: ButtonVariant;
  size?: ButtonSize;
  loading?: boolean;
  fullWidth?: boolean;
  leadingIcon?: React.ReactNode;
  trailingIcon?: React.ReactNode;
  style?: ViewStyle;
}

export function Button({
  label,
  variant = 'primary',
  size = 'md',
  loading = false,
  fullWidth = false,
  disabled,
  leadingIcon,
  trailingIcon,
  style,
  ...rest
}: ButtonProps) {
  const t = useTheme();
  // A loading button must not fire again — treat it as disabled everywhere,
  // including for assistive technology.
  const isDisabled = Boolean(disabled) || loading;

  const heights: Record<ButtonSize, number> = { sm: 40, md: 48, lg: 56 };
  const paddings: Record<ButtonSize, number> = {
    sm: t.spacing.xs,
    md: t.spacing.lg,
    lg: t.spacing['2xl'],
  };

  const palette: Record<ButtonVariant, { bg: string; pressedBg: string; border?: string; tone: 'inverse' | 'brand' | 'primary' }> = {
    primary: { bg: t.colour.brand.default, pressedBg: t.colour.brand.pressed, tone: 'inverse' },
    secondary: {
      bg: 'transparent',
      pressedBg: t.colour.brand.subtle,
      border: t.colour.brand.default,
      tone: 'brand',
    },
    tertiary: { bg: 'transparent', pressedBg: t.colour.brand.subtle, tone: 'brand' },
    danger: { bg: t.colour.status.danger, pressedBg: t.colour.status.danger, tone: 'inverse' },
  };

  const v = palette[variant];

  return (
    <Pressable
      accessibilityRole="button"
      accessibilityState={{ disabled: isDisabled, busy: loading }}
      accessibilityLabel={label}
      disabled={isDisabled}
      hitSlop={size === 'sm' ? 8 : 0}
      style={({ pressed }) =>
        StyleSheet.flatten([
          styles.base,
          {
            height: heights[size],
            paddingHorizontal: paddings[size],
            borderRadius: t.radius.pilled,
            backgroundColor: pressed && !isDisabled ? v.pressedBg : v.bg,
            borderWidth: v.border ? t.strokes.md : 0,
            borderColor: v.border,
            opacity: isDisabled ? 0.45 : 1,
            alignSelf: fullWidth ? 'stretch' : 'flex-start',
          },
          style,
        ])
      }
      {...rest}
    >
      {loading ? (
        <ActivityIndicator
          color={v.tone === 'inverse' ? t.colour.text.inverse : t.colour.brand.default}
        />
      ) : (
        <View style={styles.content}>
          {leadingIcon}
          <Text variant="bodyStrong" tone={v.tone}>
            {label}
          </Text>
          {trailingIcon}
        </View>
      )}
    </Pressable>
  );
}

const styles = StyleSheet.create({
  base: { alignItems: 'center', justifyContent: 'center', flexDirection: 'row' },
  content: { flexDirection: 'row', alignItems: 'center', gap: 8 },
});
