// Generates collation/locales_data.v: the orders of the locales of ICU 78.3 (CLDR 48) and the data the
// locale of `a.localeCompare(b, locales)` is chosen with, which collation/locales.v and
// collation/tailoring.v read.
//
// They come from ICU itself: tools/collation_dump.sh compiles tools/collation_dump.cpp with ICU's
// sources and writes its structures as text (collations.txt), and the aliases of the subtags come from
// ICU's metadata.txt. What it writes, each part compressed (raw DEFLATE, base64):
// - locales: the lines of what the locale is chosen with: the locales that Intl.Collator has with the
//   tailoring of each of their types, and the aliases of metadata.txt;
// - tailorings: a stream of numbers in LEB128 with the pairs of secondary and tertiary weights, the
//   length of each tailoring, then each tailoring: its options, the digits it maps
//   that are not ASCII, its order of the scripts, and what it maps in another way than the root (the code
//   points in order; the contexts of each one; their elements, with the primary as a difference from the
//   last one);
// - lists: one stream for each tailoring of a Han order: the code points in the order of the
//   tailoring, and the element of each one as steps from the one before.
//
// Node runs this script at development time only; veslint never runs Node.
//
// Usage: tools/collation_dump.sh DIR && node tools/gen_collation_locales.mjs DIR > collation/locales_data.v && v fmt -w collation/locales_data.v
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import { common, readRoot, unassignedPrimary } from './collation_root.mjs';

const dir = process.argv[2];
const lines = fs.readFileSync(path.join(dir, 'collations.txt'), 'utf8').split('\n').filter(Boolean);
const implicit = p => [(BigInt(p) << 32n) | BigInt(common * 0x10000 + common)];
const hex = n => `U+${n.toString(16).toUpperCase().padStart(4, '0')}`;

// --- The dump. ---
const selection = [];
const tailorings = [];
const digits = new Map();
for (const line of lines) {
  const fields = line.split(' ');
  if (fields[0] === 'T') {
    const options = parseInt(/options=([0-9A-F]+)/.exec(line)[1], 16);
    const variableTop = parseInt(/variableTop=([0-9A-F]+)/.exec(line)[1], 16);
    const numeric = parseInt(/numeric=([0-9A-F]+)/.exec(line)[1], 16);
    if (variableTop !== 0x0bffffff || numeric !== 0x10000000) throw new Error(`the variable top or the numeric primary of ${line}`);
    // Neither a case level nor a strength that is not the tertiary one.
    if ((options & 0x400) !== 0 || options >> 12 !== 2) throw new Error(`the options of ${line}`);
    tailorings.push({ name: fields[2], options, reorder: [], digits: [], points: new Map() });
    continue;
  }
  const t = tailorings.at(-1);
  if (t === undefined) {
    selection.push(line);
  } else if (fields[0] === 'O') {
    t.reorder.push([parseInt(fields[1], 16), Number(fields[2])]);
  } else if (fields[0] === 'I') {
    const cp = parseInt(fields[1], 16);
    if (digits.has(cp) && digits.get(cp) !== Number(fields[2])) throw new Error(`the value of ${hex(cp)}`);
    if (!digits.has(cp) && tailorings.length > 1) throw new Error(`${hex(cp)} is a digit of ${t.name} only`);
    digits.set(cp, Number(fields[2]));
    if (cp >= 0x660) t.digits.push([cp, Number(fields[2])]);
  } else if (fields[0] === 'C') {
    const cp = parseInt(fields[1], 16);
    const context = field => (field === '-' ? [] : field.split('.').map(h => parseInt(h, 16)));
    if (!t.points.has(cp)) t.points.set(cp, []);
    t.points.get(cp).push({ prefix: context(fields[2]), suffix: context(fields[3]), elements: fields.slice(4).flatMap(h => (h === 'implicit' ? implicit(unassignedPrimary(cp)) : [BigInt(`0x${h}`)])) });
  } else {
    // `N`: a code point that matches nothing alone, which no tailoring of ICU has.
    throw new Error(`cannot use "${line}"`);
  }
}

// --- The root of the dump is that of FractionalUCA.txt, which collation/table.v is made from. ---
const root = tailorings[0].points;
{
  const { hanPrimaries, singles, contractions, prefixed } = readRoot(path.join(dir, 'FractionalUCA.txt'));
  const element = e => (BigInt(e.p) << 32n) | BigInt(e.s * 0x10000 + e.t);
  const expected = new Map();
  const key = (prefix, cp, suffix) => `${prefix.join('.')}|${cp}|${suffix.join('.')}`;
  for (const [cp, p] of hanPrimaries) expected.set(key([], cp, []), implicit(p));
  for (const [cp, ces] of singles) expected.set(key([], cp, []), ces.map(element));
  for (const [cps, ces] of contractions) expected.set(key([], cps[0], cps.slice(1)), ces.map(element));
  for (const [prefix, cps, ces] of prefixed) expected.set(key(prefix, cps[0], cps.slice(1)), ces.map(element));
  let count = 0;
  for (const [cp, contexts] of root) {
    for (const { prefix, suffix, elements } of contexts) {
      const own = expected.get(key(prefix, cp, suffix)) ?? implicit(unassignedPrimary(cp));
      if (own.join() !== elements.join()) throw new Error(`the root: ${key(prefix, cp, suffix)}: ${own.map(e => e.toString(16))}, ICU has ${elements.map(e => e.toString(16))}`);
      if (expected.has(key(prefix, cp, suffix))) count++;
    }
  }
  if (count !== expected.size) throw new Error(`ICU has ${count} mappings of the root, not ${expected.size}`);
}

// --- The digits: runs of ten, from 0 to 9. ---
const digitStarts = [];
for (const cp of [...digits.keys()].sort((a, b) => a - b)) {
  if (digits.get(cp) === 0) digitStarts.push(cp);
  else if (digits.get(cp) !== cp - digitStarts.at(-1)) throw new Error(`${hex(cp)} is not in a run of ten digits`);
}
if (digits.size !== digitStarts.length * 10) throw new Error('a run of digits that are not ten');

// --- Streams of numbers. ---
class Bytes {
  bytes = [];
  num(n) {
    if (typeof n !== 'bigint' && (!Number.isSafeInteger(n) || n < 0)) throw new Error(`cannot write ${n}`);
    let left = BigInt(n);
    do {
      const seven = Number(left & 127n);
      left >>= 7n;
      this.bytes.push(left > 0n ? seven | 128 : seven);
    } while (left > 0n);
  }
  signed(n) {
    this.num(n >= 0 ? n * 2 : -n * 2 - 1);
  }
  points(cps, from) {
    this.num(cps.length);
    for (const cp of cps) this.signed(cp - from);
  }
}
const primaryOf = e => Number(e >> 32n);
const restOf = e => Number(e & 0xffffffffn);

// --- The Han orders. ---
// A tailoring with thousands of code points of its own gives those whose elements follow one another as
// a list: segments of code points whose elements are those of the first one, the last of them so many
// steps farther.
const lists = [];
function takeList(t) {
  const listed = [];
  for (const [cp, contexts] of t.own) {
    if (contexts.length === 1 && contexts[0].prefix.length === 0 && contexts[0].suffix.length === 0 && contexts[0].elements.length > 0) listed.push([cp, contexts[0].elements]);
  }
  if (listed.length < 5000) return null;
  const compare = (a, b) => {
    for (let i = 0; i < Math.min(a.length, b.length); i++) if (a[i] !== b[i]) return a[i] < b[i] ? -1 : 1;
    return a.length - b.length;
  };
  listed.sort((a, b) => compare(a[1], b[1]) || a[0] - b[0]);
  const segments = [];
  for (const [cp, elements] of listed) {
    const last = segments.at(-1);
    if (last && last.elements.length === elements.length && elements.slice(0, -1).every((e, i) => e === last.elements[i])) {
      const step = elements.at(-1) - last.last;
      const difference = [primaryOf(elements.at(-1)) - primaryOf(last.last), restOf(elements.at(-1)) - restOf(last.last)];
      if (difference[1] >= 0 && (last.count === 1 || step === last.step)) {
        last.step = step;
        last.difference = difference;
        last.last = elements.at(-1);
        last.count++;
        continue;
      }
    }
    segments.push({ elements, last: elements.at(-1), count: 1, step: 0n, difference: [0, 0] });
  }
  const s = new Bytes();
  s.num(segments.length);
  let primary = 0;
  for (const segment of segments) {
    s.num(segment.count);
    s.num(segment.difference[0]);
    s.num(segment.difference[1]);
    s.num(segment.elements.length);
    for (const e of segment.elements) {
      s.signed(primaryOf(e) - primary);
      s.num(restOf(e));
      primary = primaryOf(e);
    }
  }
  let previous = 0;
  for (const [cp] of listed) {
    s.signed(cp - previous);
    previous = cp;
    t.own.delete(cp);
  }
  return s;
}

// --- The tailorings. ---
const equalContexts = (a, b) => a.length === b.length && a.every((c, i) => c.prefix.join() === b[i].prefix.join() && c.suffix.join() === b[i].suffix.join() && c.elements.join() === b[i].elements.join());
for (const t of tailorings.slice(1)) {
  t.own = new Map([...t.points].filter(([cp, contexts]) => !root.has(cp) || !equalContexts(contexts, root.get(cp))));
  t.list = takeList(t);
}
const palette = new Map();
for (const t of tailorings.slice(1)) {
  for (const contexts of t.own.values()) {
    for (const { elements } of contexts) for (const e of elements) palette.set(restOf(e), (palette.get(restOf(e)) ?? 0) + 1);
  }
}
const pairs = [...palette.keys()].sort((a, b) => palette.get(b) - palette.get(a) || a - b);
const pairPlace = new Map(pairs.map((v, i) => [v, i]));
let ownCount = 0;
let contextCount = 0;
function writeTailoring(t) {
  const s = new Bytes();
  s.num(t.options);
  let previous = 0;
  const zeros = t.digits.filter(([, value]) => value === 0).map(([cp]) => cp);
  if (t.digits.length !== zeros.length * 10 || t.digits.some(([cp, value]) => !zeros.includes(cp - value))) throw new Error(`${t.name} maps a part of ten digits`);
  s.num(zeros.length);
  for (const cp of zeros) {
    s.num(cp - previous);
    previous = cp;
  }
  s.num(t.reorder.length);
  previous = 0;
  for (const [from, difference] of t.reorder) {
    s.num(from - previous);
    s.signed(difference);
    previous = from;
  }
  if (t.list) {
    lists.push(t.list);
    s.num(lists.length);
  } else {
    s.num(0);
  }
  let primary = 0;
  const elements = ces => {
    for (const e of ces) {
      s.signed(primaryOf(e) - primary);
      s.num(pairPlace.get(restOf(e)));
      primary = primaryOf(e);
    }
  };
  s.num(t.own.size);
  previous = -1;
  for (const [cp, contexts] of [...t.own].sort((a, b) => a[0] - b[0])) {
    ownCount++;
    s.num(cp - previous - 1);
    previous = cp;
    const [first] = contexts;
    if (first.prefix.length > 0 || first.suffix.length > 0) throw new Error(`${hex(cp)} has no mapping of its own in ${t.name}`);
    if (contexts.length === 1 && first.elements.length === 1) {
      s.num(0);
      elements(first.elements);
      continue;
    }
    // The contexts of a prefix are together, the one without a suffix first.
    const prefixes = new Map();
    for (const c of contexts) {
      const key = c.prefix.join();
      if (!prefixes.has(key)) {
        if (c.suffix.length > 0) throw new Error(`${hex(cp)} has no mapping without a suffix in ${t.name}`);
        prefixes.set(key, []);
      }
      prefixes.get(key).push(c);
    }
    contextCount += contexts.length;
    s.num(prefixes.size);
    for (const group of prefixes.values()) {
      s.points(group[0].prefix, cp);
      s.num(group.length);
      for (const c of group) {
        s.points(c.suffix, cp);
        s.num(c.elements.length);
        elements(c.elements);
      }
    }
  }
  return s.bytes;
}
const written = tailorings.slice(1).map(writeTailoring);
const small = new Bytes();
small.num(pairs.length);
for (const pair of pairs) small.num(pair);
small.num(digitStarts.length);
for (const [i, cp] of digitStarts.entries()) small.num(cp - (digitStarts[i - 1] ?? 0));
small.num(written.length);
for (const bytes of written) small.num(bytes.length);
const smallBytes = Buffer.from([...small.bytes, ...written.flat()]);

// --- The choice of the locale. ---
const metadata = fs.readFileSync(path.join(dir, 'metadata.txt'), 'utf8');
// aliases reads one table of the aliases of metadata.txt: [old, new] pairs.
function aliases(name) {
  const start = metadata.indexOf(`\n        ${name}{`);
  const end = metadata.indexOf('\n        }', start);
  if (start < 0 || end < 0) throw new Error(`no aliases of ${name}`);
  const table = metadata.slice(start, end);
  const found = [...table.matchAll(/\n {12}(\w+)\{\s*reason\{"[^"]*"\}\s*replacement\{"([^"]*)"\}\s*\}/g)].map(m => [m[1], m[2]]);
  if (found.length !== [...table.matchAll(/reason\{/g)].length) throw new Error(`cannot read the aliases of ${name}`);
  return found;
}
const languageAliases = aliases('language');
const regionAliases = aliases('territory').filter(([from]) => /^(?:[A-Z]{2}|\d{3})$/.test(from));
// The available locales, those with the same types together.
const localesOf = new Map();
for (const line of selection.filter(l => l.startsWith('S '))) {
  const [, name, ...types] = line.split(' ');
  const key = types.join(',');
  if (!localesOf.has(key)) localesOf.set(key, []);
  localesOf.get(key).push(name);
}
const localeLines = [...localesOf].map(([types, names]) => `S ${types} ${names.join(' ')}`);
const localeCount = [...localesOf.values()].flat().length;
// The languages that have an order, and those whose aliases have one.
const near = new Set([...localesOf.values()].flat().map(name => name.split('-')[0]));
const ownLanguages = new Set(near);
for (let size = 0; size !== near.size;) {
  size = near.size;
  for (const [from, to] of languageAliases) if (near.has(to.split('_')[0])) near.add(from.split('_')[0]);
}
near.add('und');
// The likely regions that are among the several ones of an alias; and, of a language with a script, the one
// that is not that of the language alone.
const severalRegions = new Set(regionAliases.filter(([, to]) => to.includes(' ')).flatMap(([, to]) => to.split(' ')));
const likely = new Map(selection.filter(l => l.startsWith('l ')).map(l => l.split(' ').slice(1)));
const likelyLanguages = new Map();
for (const [name, region] of likely) {
  const [language, script] = name.split('-');
  if (!ownLanguages.has(language)) continue;
  const alone = script === undefined ? undefined : likely.get(language);
  if (region === alone || !(severalRegions.has(region) || severalRegions.has(alone))) continue;
  if (!likelyLanguages.has(region)) likelyLanguages.set(region, []);
  likelyLanguages.get(region).push(name);
}
for (const [region, names] of likelyLanguages) localeLines.push(`l ${region} ${names.join(' ')}`);
// The aliases of the whole tags too (`_`), whatever their language is: a tag that is one of them has another one.
for (const [from, to] of languageAliases) {
  if (near.has(from.split('_')[0]) || near.has(to.split('_')[0])) localeLines.push(`L ${from} ${to}`);
}
for (const [from, to] of aliases('script')) localeLines.push(`C ${from} ${to}`);
for (const [from, to] of regionAliases) localeLines.push(`R ${from} ${to.replaceAll(' ', ',')}`);
for (const [from, to] of aliases('variant')) localeLines.push(`V ${from} ${to}`);

// --- The file. ---
const pack = bytes => zlib.deflateRawSync(bytes, { level: 9, memLevel: 9 }).toString('base64').replaceAll(/.{120}(?=.)/g, '$&\n');
const parts = {
  locales: Buffer.from(localeLines.join('\n')),
  tailorings: smallBytes,
};
const listParts = lists.map(s => Buffer.from(s.bytes));
const out = [];
out.push('// Code generated by tools/gen_collation_locales.mjs; DO NOT EDIT.');
out.push('');
out.push('module collation');
out.push('');
out.push(`// ICU 78.3 (CLDR 48): ${tailorings.length - 1} orders of ${localeCount} locales, with ${ownCount} code points of their own (${contextCount} contexts) and`);
out.push(`// ${lists.length} Han orders. Raw DEFLATE, in base64.`);
for (const [name, bytes] of Object.entries(parts)) {
  out.push('');
  out.push(`const ${name}_size = ${bytes.length}`);
  out.push(`const ${name}_data = r'${pack(bytes)}'`);
}
out.push('');
out.push(`const han_order_sizes = [${listParts.map(b => b.length).join(', ')}]`);
out.push('const han_order_data = [');
for (const bytes of listParts) out.push(`\tr'${pack(bytes)}',`);
out.push(']');
process.stdout.write(out.join('\n') + '\n');
