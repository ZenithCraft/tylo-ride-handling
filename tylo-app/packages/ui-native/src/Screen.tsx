import React from 'react';
import {
  KeyboardAvoidingView,
  Platform,
  SafeAreaView,
  ScrollView,
  StyleSheet,
  View,
  type ViewStyle,
} from 'react-native';

import { useTheme } from './theme';

export interface ScreenProps {
  children: React.ReactNode;
  /** Wraps content in a ScrollView. Off for map or list screens. */
  scroll?: boolean;
  /** Pinned to the bottom, outside the scroll area — primary actions live here. */
  footer?: React.ReactNode;
  padded?: boolean;
  style?: ViewStyle;
}

/**
 * Page shell.
 *
 * Every form screen in the pre-registration flow has a keyboard and a pinned
 * primary action, so keyboard avoidance and a non-scrolling footer belong
 * here rather than being re-solved per screen.
 */
export function Screen({ children, scroll = true, footer, padded = true, style }: ScreenProps) {
  const t = useTheme();
  const padding = padded ? t.spacing.md : 0;

  const body = scroll ? (
    <ScrollView
      contentContainerStyle={{ padding, flexGrow: 1 }}
      keyboardShouldPersistTaps="handled"
      showsVerticalScrollIndicator={false}
    >
      {children}
    </ScrollView>
  ) : (
    <View style={{ flex: 1, padding }}>{children}</View>
  );

  return (
    <SafeAreaView
      style={StyleSheet.flatten([
        styles.safe,
        { backgroundColor: t.colour.surface.background },
        style,
      ])}
    >
      <KeyboardAvoidingView
        style={styles.flex}
        behavior={Platform.OS === 'ios' ? 'padding' : undefined}
      >
        {body}
        {footer ? (
          <View
            style={{
              padding: t.spacing.md,
              borderTopWidth: t.strokes.md,
              borderTopColor: t.colour.border.default,
              backgroundColor: t.colour.surface.card,
            }}
          >
            {footer}
          </View>
        ) : null}
      </KeyboardAvoidingView>
    </SafeAreaView>
  );
}

const styles = StyleSheet.create({
  safe: { flex: 1 },
  flex: { flex: 1 },
});
