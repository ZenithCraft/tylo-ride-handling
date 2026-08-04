/**
 * Generates the TYLO design tokens directly from `Tylo App Design.fig`.
 *
 * The .fig is the single source of truth: 48 Figma variables and 265 shared
 * styles are read out of it and emitted as TypeScript. Nothing here is
 * hand-copied, so re-running this after a design change is the whole update
 * process — and the tokens cannot silently drift from the file the designer
 * is working in.
 *
 * File format: a .fig is a ZIP containing `canvas.fig`, which is Figma's
 * "fig-kiwi" container — a 12-byte header followed by length-prefixed blocks.
 * Block 0 is the Kiwi schema (deflate). Block 1 is the document (zstd since
 * format v106). The schema is embedded, so the document is self-describing.
 *
 *   node scripts/extract.js [path/to/Tylo App Design.fig]
 */
const fs = require('node:fs');
const path = require('node:path');
const zlib = require('node:zlib');

const DEFAULT_FIG = path.join(__dirname, '..', '..', '..', '..', 'Tylo App Design.fig');
const OUT_DIR = path.join(__dirname, '..', 'src', 'generated');
const DART_OUT = path.join(
  __dirname,
  '..',
  '..',
  '..',
  'mobile',
  'pre-register',
  'lib',
  'theme',
  'tokens.dart',
);

/**
 * The semantic layer, defined once as paths into the extracted palette.
 *
 * It lives here rather than in the TypeScript so both targets — React Native
 * and Flutter — emit from the same definition. Defining "what brand means"
 * twice is how two platforms drift apart on the same design.
 */
const SEMANTIC = {
  brand: {
    default: ['primary', 'base'],
    pressed: ['primary', '700'],
    disabled: ['primary', '100'],
    subtle: ['primary', '25'],
  },
  text: {
    primary: ['neutral', '1000'],
    secondary: ['neutral', '600'],
    tertiary: ['neutral', '400'],
    inverse: ['white'],
    brand: ['primary', 'base'],
    danger: ['error', '500'],
  },
  surface: {
    background: ['neutral', '00'],
    card: ['white'],
    raised: ['white'],
    overlay: ['neutral', '1000'],
  },
  border: {
    default: ['neutral', '25'],
    strong: ['neutral', '100'],
    focus: ['primary', 'base'],
    danger: ['error', '400'],
  },
  status: {
    success: ['success', '400'],
    warning: ['warning', '500'],
    danger: ['error', '400'],
    info: ['primary', '500'],
  },
  /** Application review states, mirroring the backend DocumentStatus enum. */
  documentStatus: {
    missing: ['neutral', '300'],
    uploaded: ['primary', '400'],
    approved: ['success', '400'],
    rejected: ['error', '400'],
  },
};

function resolveSemantic(colors) {
  const out = {};
  for (const [group, entries] of Object.entries(SEMANTIC)) {
    out[group] = {};
    for (const [key, p] of Object.entries(entries)) {
      const value = p.reduce((acc, seg) => (acc == null ? acc : acc[seg]), colors);
      if (typeof value !== 'string') {
        throw new Error(`semantic ${group}.${key} → ${p.join('.')} not found in palette`);
      }
      out[group][key] = value;
    }
  }
  return out;
}

// ── Kiwi reader ─────────────────────────────────────────────────────────────

const f32 = new Float32Array(1);
const u32 = new Uint32Array(f32.buffer);

class Reader {
  constructor(buf) {
    this.d = buf;
    this.i = 0;
  }
  byte() {
    return this.d[this.i++];
  }
  bool() {
    return this.d[this.i++] !== 0;
  }
  varuint() {
    let v = 0;
    let s = 0;
    let b;
    do {
      b = this.d[this.i++];
      v |= (b & 0x7f) << s;
      s += 7;
    } while (b & 0x80);
    return v >>> 0;
  }
  varint() {
    const v = this.varuint();
    return v & 1 ? ~(v >>> 1) : v >>> 1;
  }
  varfloat() {
    if (this.d[this.i] === 0) {
      this.i++;
      return 0;
    }
    let bits =
      this.d[this.i] |
      (this.d[this.i + 1] << 8) |
      (this.d[this.i + 2] << 16) |
      (this.d[this.i + 3] << 24);
    this.i += 4;
    bits = (bits << 23) | (bits >>> 9);
    u32[0] = bits >>> 0;
    return f32[0];
  }
  varuint64() {
    let v = 0n;
    let s = 0n;
    let b;
    do {
      b = this.d[this.i++];
      v |= BigInt(b & 0x7f) << s;
      s += 7n;
    } while (b & 0x80);
    return v;
  }
  varint64() {
    const v = this.varuint64();
    return v & 1n ? ~(v >> 1n) : v >> 1n;
  }
  string() {
    const start = this.i;
    while (this.d[this.i] !== 0) this.i++;
    const s = this.d.toString('utf8', start, this.i);
    this.i++;
    return s;
  }
}

const KIND = { ENUM: 0, STRUCT: 1, MESSAGE: 2 };

function decodeSchema(buf) {
  const r = new Reader(buf);
  const n = r.varuint();
  const defs = [];
  for (let i = 0; i < n; i++) {
    const name = r.string();
    const kind = r.byte();
    const fc = r.varuint();
    const fields = [];
    for (let j = 0; j < fc; j++) {
      fields.push({
        name: r.string(),
        type: r.varint(),
        isArray: r.bool(),
        value: r.varuint(),
      });
    }
    const byId = new Map(fields.map((f) => [f.value, f]));
    defs.push({ name, kind, fields, byId });
  }
  return defs;
}

function makeDecoder(defs) {
  function single(r, type) {
    switch (type) {
      case -1:
        return r.bool();
      case -2:
        return r.byte();
      case -3:
        return r.varint();
      case -4:
        return r.varuint();
      case -5:
        return r.varfloat();
      case -6:
        return r.string();
      case -7:
        return Number(r.varint64());
      case -8:
        return Number(r.varuint64());
      default:
        return decode(r, type);
    }
  }
  function value(r, fld) {
    if (!fld.isArray) return single(r, fld.type);
    const n = r.varuint();
    const a = new Array(n);
    for (let k = 0; k < n; k++) a[k] = single(r, fld.type);
    return a;
  }
  function decode(r, idx) {
    const def = defs[idx];
    if (def.kind === KIND.ENUM) {
      const v = r.varuint();
      return def.byId.get(v)?.name ?? v;
    }
    if (def.kind === KIND.STRUCT) {
      const o = {};
      for (const f of def.fields) o[f.name] = value(r, f);
      return o;
    }
    const o = {};
    for (;;) {
      const id = r.varuint();
      if (id === 0) break;
      const f = def.byId.get(id);
      // Kiwi cannot skip an unknown field — its wire format is not
      // self-delimiting — so stop rather than decode garbage.
      if (!f) {
        o.__stopped = id;
        break;
      }
      o[f.name] = value(r, f);
    }
    return o;
  }
  return decode;
}

/**
 * Reads `canvas.fig` out of the .fig ZIP without shelling out to `unzip`.
 *
 * Entries are located through the central directory rather than by walking
 * local headers: Figma sets the data-descriptor flag, which leaves the
 * compressed/uncompressed sizes in each local header as zero. Only the
 * central directory carries the real values.
 */
function readCanvas(figPath) {
  const buf = fs.readFileSync(figPath);

  // End of central directory — scan back over the optional trailing comment.
  let eocd = -1;
  for (let i = buf.length - 22; i >= 0 && i > buf.length - 22 - 0xffff; i--) {
    if (buf.readUInt32LE(i) === 0x06054b50) {
      eocd = i;
      break;
    }
  }
  if (eocd === -1) throw new Error('not a ZIP archive (no end-of-central-directory)');

  const entries = buf.readUInt16LE(eocd + 10);
  let p = buf.readUInt32LE(eocd + 16);

  for (let n = 0; n < entries; n++) {
    if (buf.readUInt32LE(p) !== 0x02014b50) break;

    const method = buf.readUInt16LE(p + 10);
    const compSize = buf.readUInt32LE(p + 20);
    const nameLen = buf.readUInt16LE(p + 28);
    const extraLen = buf.readUInt16LE(p + 30);
    const commentLen = buf.readUInt16LE(p + 32);
    const localOffset = buf.readUInt32LE(p + 42);
    const name = buf.toString('utf8', p + 46, p + 46 + nameLen);

    if (name === 'canvas.fig') {
      // The local header's own name/extra lengths give the payload start.
      const lNameLen = buf.readUInt16LE(localOffset + 26);
      const lExtraLen = buf.readUInt16LE(localOffset + 28);
      const dataStart = localOffset + 30 + lNameLen + lExtraLen;
      const raw = buf.subarray(dataStart, dataStart + compSize);
      return method === 0 ? raw : zlib.inflateRawSync(raw);
    }

    p += 46 + nameLen + extraLen + commentLen;
  }

  throw new Error('canvas.fig not found inside the .fig archive');
}

function parseFig(figPath) {
  const canvas = readCanvas(figPath);
  if (canvas.toString('latin1', 0, 8) !== 'fig-kiwi') {
    throw new Error('canvas.fig is not a fig-kiwi container');
  }

  let i = 12;
  const blocks = [];
  while (i + 4 <= canvas.length) {
    const len = canvas.readUInt32LE(i);
    i += 4;
    if (len === 0 || i + len > canvas.length) break;
    const raw = canvas.subarray(i, i + len);
    i += len;

    let out;
    if (raw.length >= 4 && raw.readUInt32LE(0) === 0xfd2fb528) {
      // zstd — Node 20 has no built-in decoder
      const fzstd = require('fzstd');
      out = Buffer.from(fzstd.decompress(new Uint8Array(raw)));
    } else {
      try {
        out = zlib.inflateRawSync(raw);
      } catch {
        out = raw;
      }
    }
    blocks.push(out);
  }

  const defs = decodeSchema(blocks[0]);
  const decode = makeDecoder(defs);
  const rootIndex = defs.findIndex((d) => d.name === 'Message');
  return decode(new Reader(blocks[1]), rootIndex);
}

// ── token extraction ────────────────────────────────────────────────────────

const gid = (g) => (g ? `${g.sessionID}:${g.localID}` : null);

function hex(c) {
  const to = (v) =>
    Math.round(Math.max(0, Math.min(1, v ?? 0)) * 255)
      .toString(16)
      .padStart(2, '0');
  const base = `#${to(c.r)}${to(c.g)}${to(c.b)}`.toUpperCase();
  return c.a !== undefined && c.a < 0.999 ? `${base}${to(c.a)}` : base;
}

/** "Colors/Primary/500" → ['primary', '500'] */
function pathParts(name) {
  return String(name)
    .split('/')
    .slice(1)
    .map((p) => p.trim());
}

const camel = (s) =>
  s
    .replace(/[^a-zA-Z0-9]+(.)/g, (_, c) => c.toUpperCase())
    .replace(/^[A-Z]/, (c) => c.toLowerCase());

/** Numeric ramp steps stay numeric-looking; words become camelCase keys. */
const keyFor = (s) => (/^\d+$/.test(s) ? s : camel(s));

/**
 * Variable names repeat their collection ("Spacing MD" inside the Spacing
 * set), which would read as `spacing.spacingMD`. Strip the redundant prefix
 * so call sites read `spacing.md` / `radius.pilled` / `fontSizes.xs`.
 */
const SET_PREFIX = {
  Spacing: /^spacing\s+/i,
  Radius: /^radius\s+/i,
  Strokes: /^stroke\s+/i,
  'Font Sizes': /^text\s+/i,
};

function scaleKey(setName, varName) {
  const stripped = String(varName).replace(SET_PREFIX[setName] ?? /^$/, '').trim();
  if (!stripped) return camel(varName);
  if (/^null$/i.test(stripped)) return 'none';
  // "4XS", "2XL", "MD" → "4xs", "2xl", "md"; "Huge 1" → "huge1"
  if (/^[0-9]*[a-z]{1,3}$/i.test(stripped.replace(/\s+/g, ''))) {
    return stripped.replace(/\s+/g, '').toLowerCase();
  }
  return camel(stripped);
}

function extract(root) {
  const nodes = root.nodeChanges ?? [];

  const sets = new Map(
    nodes.filter((n) => n.type === 'VARIABLE_SET').map((n) => [gid(n.guid), n.name]),
  );

  const variables = [];
  for (const n of nodes.filter((x) => x.type === 'VARIABLE')) {
    const v = n.variableDataValues?.entries?.[0]?.variableData?.value ?? {};
    let value = null;
    if (v.textValue !== undefined) value = v.textValue;
    else if (v.floatValue !== undefined) value = v.floatValue;
    else if (v.colorValue !== undefined) value = hex(v.colorValue);
    else if (v.boolValue !== undefined) value = v.boolValue;
    if (value === null) continue;

    variables.push({
      set: sets.get(gid(n.variableSetID?.guid)) ?? 'unknown',
      name: n.name,
      value,
    });
  }

  const colors = {};
  const textStyles = {};
  const shadows = {};
  /** Same style name defined twice with different values — a design-file bug. */
  const conflicts = [];

  const setColor = (target, key, value, fullName) => {
    if (target[key] !== undefined && target[key] !== value) {
      conflicts.push({ name: fullName, kept: target[key], discarded: value });
      return; // first definition wins, deterministically
    }
    target[key] = value;
  };

  for (const n of nodes.filter((x) => x.styleType)) {
    const parts = pathParts(n.name);
    if (!parts.length) continue;

    if (n.styleType === 'FILL') {
      const paint = n.fillPaints?.find((p) => p.type === 'SOLID' && p.color);
      if (!paint) continue; // gradients are not representable as a token
      if (parts.length === 1) {
        setColor(colors, keyFor(parts[0]), hex(paint.color), n.name);
      } else {
        const group = keyFor(parts[0]);
        colors[group] ??= {};
        if (typeof colors[group] === 'string') continue;
        setColor(colors[group], keyFor(parts.slice(1).join(' ')), hex(paint.color), n.name);
      }
    }

    if (n.styleType === 'TEXT' && n.fontName?.family) {
      textStyles[parts.join('.')] = {
        fontFamily: n.fontName.family,
        fontWeight: n.fontName.style ?? 'Regular',
        fontSize: n.fontSize,
        ...(n.lineHeight?.value !== undefined
          ? { lineHeight: n.lineHeight.value, lineHeightUnit: n.lineHeight.units ?? 'PERCENT' }
          : {}),
        ...(n.letterSpacing?.value ? { letterSpacing: n.letterSpacing.value } : {}),
      };
    }

    if (n.styleType === 'EFFECT' && Array.isArray(n.effects) && n.effects.length) {
      const e = n.effects.find((x) => x.color) ?? n.effects[0];
      shadows[keyFor(parts.join(' '))] = {
        radius: e.radius ?? 0,
        offsetX: e.offset?.x ?? 0,
        offsetY: e.offset?.y ?? 0,
        color: e.color ? hex(e.color) : '#00000000',
      };
    }
  }

  // The "unknown" bucket holds variables whose collection was deleted in
  // Figma (duplicated spacing values, an orphaned Manrope family). They are
  // excluded deliberately — emitting them would ship dead tokens.
  const bySet = (setName) =>
    Object.fromEntries(
      variables
        .filter((v) => v.set === setName)
        .map((v) => [scaleKey(setName, v.name), v.value]),
    );

  return {
    colors,
    textStyles,
    shadows,
    fontSizes: bySet('Font Sizes'),
    spacing: bySet('Spacing'),
    radius: bySet('Radius'),
    strokes: bySet('Strokes'),
    families: bySet('Families'),
    conflicts,
    counts: {
      variables: variables.length,
      styles: nodes.filter((n) => n.styleType).length,
      nodes: nodes.length,
    },
  };
}

// ── emit ────────────────────────────────────────────────────────────────────

const BANNER = `// GENERATED FILE — do not edit.
// Source: Tylo App Design.fig · regenerate with \`npm run extract\` in packages/tokens.
`;

function emit(name, body) {
  fs.writeFileSync(path.join(OUT_DIR, `${name}.ts`), `${BANNER}\n${body}\n`);
}

function asConst(name, value) {
  return `export const ${name} = ${JSON.stringify(value, null, 2)} as const;`;
}

// ── Dart emitter ────────────────────────────────────────────────────────────

/** `#RRGGBB` / `#RRGGBBAA` → Dart `Color(0xAARRGGBB)`. */
function dartColor(h) {
  const s = h.replace('#', '');
  const rgb = s.slice(0, 6);
  const alpha = s.length === 8 ? s.slice(6, 8) : 'FF';
  return `Color(0x${alpha}${rgb})`;
}

/**
 * Dart reserved words that collide with token names. `default` is the one
 * that actually bites — `semantic.brand.default` and `semantic.border.default`
 * both emit it, and `static const default = …` will not parse.
 */
const DART_RESERVED = new Set([
  'default',
  'class',
  'const',
  'new',
  'switch',
  'this',
  'true',
  'false',
  'null',
  'is',
  'in',
  'var',
  'final',
  'static',
  'void',
  'with',
  'super',
  'return',
]);

const dartKey = (k) => {
  const camelised = String(k).replace(/[^a-zA-Z0-9]+(.)/g, (_, c) => c.toUpperCase());
  // Dart identifiers cannot start with a digit, and the scales are full of
  // keys like "4xs" and "25": "4xs" → "x4xs", "25" → "x25".
  const safe = /^[0-9]/.test(camelised) ? `x${camelised}` : camelised;
  return DART_RESERVED.has(safe) ? `${safe}Color` : safe;
};

/** `primary` + `500` → `primary500`; `primary` + `base` → `primaryBase`. */
const joinKey = (group, step) =>
  `${group}${String(step).charAt(0).toUpperCase()}${String(step).slice(1)}`;

function dartClass(name, entries, render) {
  const body = entries.map(([k, v]) => `  static const ${dartKey(k)} = ${render(v)};`).join('\n');
  return `abstract final class ${name} {\n${body}\n}`;
}

function emitDart(tokens, semanticColors) {
  const blocks = [];

  blocks.push(`// GENERATED FILE — do not edit.
// Source: Tylo App Design.fig · regenerate with \`npm run extract\` in packages/tokens.
//
// Emitted from the same extraction as the TypeScript tokens, so the Flutter
// and React Native apps cannot drift apart on the same design.

import 'package:flutter/material.dart';`);

  // full palette, flattened as Group + step  (primary25, neutral1000, …)
  const flat = [];
  for (const [group, value] of Object.entries(tokens.colors)) {
    if (typeof value === 'string') flat.push([group, value]);
    else for (const [step, v] of Object.entries(value)) flat.push([joinKey(group, step), v]);
  }
  blocks.push(dartClass('TyloPalette', flat, dartColor));

  for (const [group, entries] of Object.entries(semanticColors)) {
    blocks.push(
      dartClass(
        `Tylo${group.charAt(0).toUpperCase()}${group.slice(1)}`,
        Object.entries(entries),
        dartColor,
      ),
    );
  }

  const num = (v) => (Number.isInteger(v) ? `${v}.0` : String(v));
  blocks.push(dartClass('TyloSpacing', Object.entries(tokens.spacing), num));
  blocks.push(dartClass('TyloRadius', Object.entries(tokens.radius), num));
  blocks.push(
    dartClass('TyloStroke', Object.entries(tokens.strokes).filter(([, v]) => typeof v === 'number'), num),
  );
  blocks.push(dartClass('TyloFontSize', Object.entries(tokens.fontSizes), num));
  blocks.push(
    dartClass('TyloFontFamily', Object.entries(tokens.families), (v) => JSON.stringify(v)),
  );

  // Effect styles as ready-to-use BoxShadow lists. Flutter takes a list, and
  // every surface in the app wants the same one, so emitting the constructed
  // value keeps call sites free of geometry.
  const shadows = Object.entries(tokens.shadows).map(([name, s]) => [
    name,
    `[BoxShadow(color: ${dartColor(s.color)}, blurRadius: ${num(s.radius)}, ` +
      `offset: Offset(${num(s.offsetX)}, ${num(s.offsetY)}))]`,
  ]);
  blocks.push(
    `abstract final class TyloShadow {\n${shadows
      .map(([k, v]) => `  static const List<BoxShadow> ${dartKey(k)} = ${v};`)
      .join('\n')}\n}`,
  );

  fs.mkdirSync(path.dirname(DART_OUT), { recursive: true });
  fs.writeFileSync(DART_OUT, `${blocks.join('\n\n')}\n`);
}

function main() {
  const figPath = process.argv[2] ?? DEFAULT_FIG;
  if (!fs.existsSync(figPath)) {
    console.error(`design file not found: ${figPath}`);
    process.exit(1);
  }

  console.log(`reading ${path.basename(figPath)}`);
  const tokens = extract(parseFig(figPath));

  fs.mkdirSync(OUT_DIR, { recursive: true });

  emit('colors', asConst('colors', tokens.colors));
  emit('typography', [
    asConst('fontFamilies', tokens.families),
    '',
    asConst('fontSizes', tokens.fontSizes),
    '',
    asConst('textStyles', tokens.textStyles),
  ].join('\n'));
  emit('layout', [
    asConst('spacing', tokens.spacing),
    '',
    asConst('radius', tokens.radius),
    '',
    asConst('strokes', tokens.strokes),
  ].join('\n'));
  emit('shadows', asConst('shadows', tokens.shadows));

  const semanticColors = resolveSemantic(tokens.colors);
  emit('semantic', asConst('semantic', semanticColors));

  emit(
    'index',
    [
      `export * from './colors';`,
      `export * from './typography';`,
      `export * from './layout';`,
      `export * from './shadows';`,
      `export * from './semantic';`,
    ].join('\n'),
  );

  emitDart(tokens, semanticColors);
  console.log(`  dart: ${path.relative(process.cwd(), DART_OUT)}`);

  console.log(
    `  ${tokens.counts.nodes} nodes · ${tokens.counts.variables} variables · ${tokens.counts.styles} styles`,
  );
  console.log(
    `  emitted: ${Object.keys(tokens.colors).length} colour groups · ` +
      `${Object.keys(tokens.textStyles).length} text styles · ` +
      `${Object.keys(tokens.shadows).length} shadows`,
  );

  if (tokens.conflicts.length) {
    console.log(
      `\n  ${tokens.conflicts.length} duplicate style name(s) in the design file — ` +
        `first definition kept:`,
    );
    for (const c of tokens.conflicts) {
      console.log(`    ${c.name.padEnd(34)} kept ${c.kept}  discarded ${c.discarded}`);
    }
  }
}

main();
