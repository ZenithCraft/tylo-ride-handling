import React, { useRef } from 'react';
import {
  Platform,
  Pressable,
  StyleSheet,
  TextInput,
  View,
  type NativeSyntheticEvent,
  type TextInputKeyPressEventData,
} from 'react-native';

import { Text } from './Text';
import { useTheme } from './theme';

export interface OTPInputProps {
  value: string;
  onChange: (value: string) => void;
  length?: number;
  error?: string;
  autoFocus?: boolean;
  onComplete?: (value: string) => void;
}

/**
 * Segmented one-time-code entry.
 *
 * A single hidden TextInput backs every box rather than one input per digit:
 * it keeps platform SMS autofill working (`oneTimeCode` / `sms-otp`), which
 * per-box implementations break, and it makes paste behave.
 */
export function OTPInput({
  value,
  onChange,
  length = 6,
  error,
  autoFocus,
  onComplete,
}: OTPInputProps) {
  const t = useTheme();
  const inputRef = useRef<TextInput>(null);
  const digits = value.split('').slice(0, length);

  const handleChange = (next: string) => {
    const cleaned = next.replace(/\D/g, '').slice(0, length);
    onChange(cleaned);
    if (cleaned.length === length) onComplete?.(cleaned);
  };

  // Android does not always emit a change event when clearing an empty field.
  const handleKeyPress = (e: NativeSyntheticEvent<TextInputKeyPressEventData>) => {
    if (e.nativeEvent.key === 'Backspace' && value.length === 0) onChange('');
  };

  return (
    <View>
      <Pressable
        style={styles.row}
        onPress={() => inputRef.current?.focus()}
        accessibilityRole="none"
      >
        {Array.from({ length }).map((_, i) => {
          const filled = i < digits.length;
          const active = i === digits.length;
          return (
            <View
              key={i}
              style={StyleSheet.flatten([
                styles.box,
                {
                  borderRadius: t.radius.md,
                  borderWidth: active || error ? t.strokes.lg : t.strokes.md,
                  borderColor: error
                    ? t.colour.border.danger
                    : active
                      ? t.colour.border.focus
                      : t.colour.border.default,
                  backgroundColor: t.colour.surface.card,
                },
              ])}
            >
              <Text variant="title">{filled ? digits[i] : ''}</Text>
            </View>
          );
        })}
      </Pressable>

      <TextInput
        ref={inputRef}
        value={value}
        onChangeText={handleChange}
        onKeyPress={handleKeyPress}
        keyboardType="number-pad"
        textContentType="oneTimeCode"
        autoComplete={Platform.OS === 'android' ? 'sms-otp' : 'one-time-code'}
        maxLength={length}
        autoFocus={autoFocus}
        accessibilityLabel={`${length}-digit verification code`}
        style={styles.hidden}
      />

      {error ? (
        <Text variant="caption" tone="danger" style={styles.error}>
          {error}
        </Text>
      ) : null}
    </View>
  );
}

const styles = StyleSheet.create({
  row: { flexDirection: 'row', gap: 10, justifyContent: 'center' },
  box: { width: 48, height: 56, alignItems: 'center', justifyContent: 'center' },
  // Off-screen rather than display:none — a hidden input cannot hold focus.
  hidden: { position: 'absolute', opacity: 0, height: 1, width: 1 },
  error: { marginTop: 8, textAlign: 'center' },
});
