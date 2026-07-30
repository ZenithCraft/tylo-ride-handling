import React, { createContext, useContext, useMemo } from 'react';
import { semantic, layout, type, colors, textStyles } from '@tylo/tokens';

/**
 * The theme is the tokens, narrowed to what a component should reach for.
 *
 * Components read `theme.colour.*` (semantic) rather than the raw ramps, so a
 * palette change lands in one place. The raw ramps stay reachable via
 * `theme.palette` for the rare case that needs a specific step.
 */
export interface Theme {
  colour: typeof semantic;
  palette: typeof colors;
  spacing: typeof layout.spacing;
  radius: typeof layout.radius;
  strokes: typeof layout.strokes;
  font: { display: string; body: string; size: typeof type.size };
  textStyles: typeof textStyles;
}

export const defaultTheme: Theme = {
  colour: semantic,
  palette: colors,
  spacing: layout.spacing,
  radius: layout.radius,
  strokes: layout.strokes,
  font: { display: type.display, body: type.body, size: type.size },
  textStyles,
};

const ThemeContext = createContext<Theme>(defaultTheme);

export function ThemeProvider({
  theme,
  children,
}: {
  theme?: Partial<Theme>;
  children: React.ReactNode;
}) {
  const value = useMemo(() => ({ ...defaultTheme, ...theme }), [theme]);
  return <ThemeContext.Provider value={value}>{children}</ThemeContext.Provider>;
}

/**
 * Falls back to the default theme rather than throwing when no provider is
 * mounted — a component rendered in a test or a Storybook story should still
 * look right without ceremony.
 */
export const useTheme = (): Theme => useContext(ThemeContext);
