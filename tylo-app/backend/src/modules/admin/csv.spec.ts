import { csvEscape, csvRow } from './csv';

describe('csvEscape', () => {
  it('passes plain values through', () => {
    expect(csvEscape('Miami')).toBe('Miami');
    expect(csvEscape(2020)).toBe('2020');
  });

  it('renders null and undefined as empty', () => {
    expect(csvEscape(null)).toBe('');
    expect(csvEscape(undefined)).toBe('');
  });

  it('quotes fields containing a comma, quote or newline', () => {
    expect(csvEscape('Miami, FL')).toBe('"Miami, FL"');
    expect(csvEscape('5" screen')).toBe('"5"" screen"');
    expect(csvEscape('line1\nline2')).toBe('"line1\nline2"');
  });

  // A driver can put a formula in their surname; Excel would execute it when
  // the client opens the export.
  it('neutralises formula injection', () => {
    expect(csvEscape('=HYPERLINK("http://evil","click")')).toBe(
      '"\'=HYPERLINK(""http://evil"",""click"")"',
    );
    expect(csvEscape('+1')).toBe("'+1");
    expect(csvEscape('-1')).toBe("'-1");
    expect(csvEscape('@cmd')).toBe("'@cmd");
  });

  it('builds a terminated row', () => {
    expect(csvRow(['a', 'b, c', 1])).toBe('a,"b, c",1\n');
  });
});
