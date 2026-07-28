/**
 * RFC 4180 field escaping, plus formula-injection defence.
 *
 * A driver can type `=HYPERLINK(...)` into their surname. Excel executes that
 * when the exported CSV is opened, so a leading =, +, - or @ is prefixed with
 * an apostrophe, which Excel treats as literal text.
 */
export function csvEscape(value: unknown): string {
  const s = stringify(value);
  const guarded = /^[=+\-@\t\r]/.test(s) ? `'${s}` : s;
  return /[",\n\r]/.test(guarded) ? `"${guarded.replace(/"/g, '""')}"` : guarded;
}

export function csvRow(values: unknown[]): string {
  return `${values.map(csvEscape).join(',')}\n`;
}

/**
 * Explicit rather than `String(value)`: an object reaching a CSV cell should
 * never silently become "[object Object]" in a file the client opens.
 */
function stringify(value: unknown): string {
  if (value === null || value === undefined) return '';
  if (typeof value === 'string') return value;
  if (typeof value === 'number' || typeof value === 'boolean' || typeof value === 'bigint') {
    return value.toString();
  }
  if (value instanceof Date) return value.toISOString();
  return JSON.stringify(value) ?? '';
}
