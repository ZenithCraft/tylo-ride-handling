import React from 'react';
import { StyleSheet, View } from 'react-native';

import { Text } from './Text';
import { useTheme } from './theme';

export interface ProgressStepperProps {
  steps: string[];
  /** Zero-based index of the step in progress. */
  current: number;
  /** Steps the driver has finished — may include ones after `current`. */
  completed?: number[];
}

/**
 * The onboarding header.
 *
 * `completed` is separate from `current` deliberately: the backend tracks
 * `completedSteps` independently of `nextStep`, so a driver who returns to
 * fix step 1 while step 3 is done shows both states honestly.
 */
export function ProgressStepper({ steps, current, completed = [] }: ProgressStepperProps) {
  const t = useTheme();

  return (
    <View
      accessibilityRole="progressbar"
      accessibilityValue={{ min: 1, max: steps.length, now: current + 1 }}
      accessibilityLabel={`Step ${current + 1} of ${steps.length}: ${steps[current] ?? ''}`}
    >
      <View style={styles.track}>
        {steps.map((step, i) => {
          const isDone = completed.includes(i);
          const isCurrent = i === current;
          const colour = isDone || isCurrent ? t.colour.brand.default : t.palette.neutral['25'];

          return (
            <View key={step} style={styles.segment}>
              <View
                style={StyleSheet.flatten([
                  styles.bar,
                  { backgroundColor: colour, borderRadius: t.radius.pilled },
                ])}
              />
            </View>
          );
        })}
      </View>

      <Text variant="caption" tone="secondary" style={{ marginTop: t.spacing['3xs'] }}>
        Step {current + 1} of {steps.length} · {steps[current]}
      </Text>
    </View>
  );
}

const styles = StyleSheet.create({
  track: { flexDirection: 'row', gap: 6 },
  segment: { flex: 1 },
  bar: { height: 4 },
});
