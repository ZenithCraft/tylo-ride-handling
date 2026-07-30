import React from 'react';
import { Pressable, StyleSheet, View, type ViewProps, type ViewStyle } from 'react-native';

import { useTheme } from './theme';

export interface CardProps extends ViewProps {
  padded?: boolean;
  onPress?: () => void;
  style?: ViewStyle;
}

export function Card({ padded = true, onPress, style, children, ...rest }: CardProps) {
  const t = useTheme();

  const base: ViewStyle = {
    backgroundColor: t.colour.surface.card,
    borderRadius: t.radius.lg,
    padding: padded ? t.spacing.md : 0,
    borderWidth: t.strokes.md,
    borderColor: t.colour.border.default,
  };

  if (onPress) {
    return (
      <Pressable
        accessibilityRole="button"
        onPress={onPress}
        style={({ pressed }) =>
          StyleSheet.flatten([base, pressed ? { opacity: 0.75 } : null, style])
        }
        {...rest}
      >
        {children}
      </Pressable>
    );
  }

  return (
    <View style={StyleSheet.flatten([base, style])} {...rest}>
      {children}
    </View>
  );
}
