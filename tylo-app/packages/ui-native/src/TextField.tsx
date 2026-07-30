import React, { useState } from 'react';
import {
  StyleSheet,
  TextInput,
  View,
  type TextInputProps,
  type ViewStyle,
} from 'react-native';

import { Text } from './Text';
import { useTheme } from './theme';

export interface TextFieldProps extends Omit<TextInputProps, 'style'> {
  label?: string;
  /** Shown under the field; replaced by `error` when present. */
  hint?: string;
  error?: string;
  required?: boolean;
  leadingIcon?: React.ReactNode;
  trailingIcon?: React.ReactNode;
  containerStyle?: ViewStyle;
}

export function TextField({
  label,
  hint,
  error,
  required,
  leadingIcon,
  trailingIcon,
  containerStyle,
  onFocus,
  onBlur,
  editable = true,
  ...rest
}: TextFieldProps) {
  const t = useTheme();
  const [focused, setFocused] = useState(false);

  const borderColour = error
    ? t.colour.border.danger
    : focused
      ? t.colour.border.focus
      : t.colour.border.default;

  return (
    <View style={containerStyle}>
      {label ? (
        <Text variant="label" tone="secondary" style={styles.label}>
          {label}
          {required ? ' *' : ''}
        </Text>
      ) : null}

      <View
        style={StyleSheet.flatten([
          styles.field,
          {
            borderColor: borderColour,
            borderWidth: focused || error ? t.strokes.lg : t.strokes.md,
            borderRadius: t.radius.md,
            paddingHorizontal: t.spacing.md,
            backgroundColor: editable ? t.colour.surface.card : t.colour.surface.background,
          },
        ])}
      >
        {leadingIcon}
        <TextInput
          style={StyleSheet.flatten([
            styles.input,
            { color: t.colour.text.primary, fontFamily: t.font.body, fontSize: t.font.size.md },
          ])}
          placeholderTextColor={t.colour.text.tertiary}
          editable={editable}
          // Announce the error to screen readers, not just visually.
          accessibilityLabel={label}
          accessibilityHint={error ?? hint}
          onFocus={(e) => {
            setFocused(true);
            onFocus?.(e);
          }}
          onBlur={(e) => {
            setFocused(false);
            onBlur?.(e);
          }}
          {...rest}
        />
        {trailingIcon}
      </View>

      {error || hint ? (
        <Text variant="caption" tone={error ? 'danger' : 'tertiary'} style={styles.hint}>
          {error ?? hint}
        </Text>
      ) : null}
    </View>
  );
}

const styles = StyleSheet.create({
  label: { marginBottom: 6 },
  field: { flexDirection: 'row', alignItems: 'center', height: 52, gap: 8 },
  input: { flex: 1, padding: 0 },
  hint: { marginTop: 6 },
});
