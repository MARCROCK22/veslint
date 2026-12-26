// Generates collation/table.v: the data of collation/collation.v, which compares strings as Node's
// `a.localeCompare(b)` does (ICU's root collation, which the en-US locale uses, at its default
// strength, tertiary).
//
// The collation elements come from ICU's own source of its root collation, FractionalUCA.txt of
// ICU 78.3 (UCA 17.0.0, CLDR 48), which tools/unicode/c/genuca/genuca.cpp builds ucadata.icu from,
// read as genuca and CollationBaseDataBuilder read it:
// - a mapping `XXXX YYYY; [p, s, t][…]` gives the collation elements of a code point or of a
//   contraction, `XXXX | YYYY; […]` those of YYYY after the prefix XXXX; a weight is up to four
//   bytes (primary) or two (secondary, tertiary), left-aligned; `[U+XXXX…]` is the element of
//   another code point (a Han character), with the secondary and tertiary weights after it, if any;
// - contractions that start with U+FDD0 only feed the inverse table (not compared strings);
//   U+FDD1 U+FDD0 is the first unassigned primary (FE040200); U+FFFD, U+FFFE and U+FFFF have
//   fixed elements (FFFD0505, the merge separator 02000505, FFFF0505);
// - Han characters (Unified_Ideograph) are in the radical-stroke order of the [radical] lines
//   (Node's ICU data is "ucadata-unihan", the default of ICU's data build), with the primaries that
//   CollationBaseDataBuilder::initHanRanges gives them, above every explicit one and below the
//   unassigned code points (Collation::unassignedPrimaryFromCodePoint: by code point, after a gap
//   before U+0000), which also cover lone surrogates.
// The weights are those of ICU, so that a tailoring (tools/gen_collation_locales.mjs) can put its own
// between them.
//
// Node normalizes (V8 turns ICU's normalization mode on), the way of ICU's
// FCDUTF16CollationIterator: the text is read as it is where it passes the FCD check, and only
// the segments that fail it are replaced by their NFD; so the table keeps every mapping (those of
// precomposed characters and contractions that are not in NFD are used on FCD text), and the
// canonical decompositions and the order of the canonical combining classes, for the FCD check and
// the NFD of the segments, come from String.prototype.normalize of the Node that runs this script,
// as tools/gen_unicode_normalization.mjs takes them.
//
// The data is a stream of unsigned numbers, five bits per character of a 64-character alphabet,
// the sixth bit set on every character but the last of a number (collation.v decodes it).
//
// Node runs this script at development time only; veslint never runs Node.
//
// Usage: node tools/gen_collation_table.mjs build/upstream/collation/FractionalUCA.txt > collation/table.v && v fmt -w collation/table.v
// (FractionalUCA.txt: https://raw.githubusercontent.com/unicode-org/icu/release-78.3/icu4c/source/data/unidata/FractionalUCA.txt)
import { common, readRoot } from './collation_root.mjs';
import { Stream } from './packed.mjs';

if (process.versions.icu !== '78.3' || process.versions.unicode !== '17.0') {
  throw new Error(`Node ${process.version} has ICU ${process.versions.icu} and Unicode ${process.versions.unicode}, not 78.3 and 17.0`);
}
const { hanGroup, hanLeadByte, singles, contractions, prefixed } = readRoot(process.argv[2]);
const hex = n => `U+${n.toString(16).toUpperCase().padStart(4, '0')}`;
const codePoints = text => [...text].map(c => c.codePointAt(0));
const text = points => String.fromCodePoint(...points);
const same = (a, b) => a.length === b.length && a.every((x, i) => x === b[i]);
const nfd = points => codePoints(text(points).normalize('NFD'));
const isSurrogate = cp => cp >= 0xd800 && cp <= 0xdfff;
const isSyllable = cp => cp >= 0xac00 && cp <= 0xd7a3;

const allElements = [...singles.values(), ...contractions.map(c => c[1]), ...prefixed.map(p => p[2])].flat();
// The primaries but those of the Han characters, which collation.v computes: the elements have their
// place in this list.
const primaries = [...new Set([0, ...allElements.filter(e => e.han === undefined).map(e => e.p)])].sort((a, b) => a - b);
const primaryPlace = new Map(primaries.map((p, i) => [p, i]));
// The place of the primary of an element, null for that of a Han character.
const finalPrimary = e => (e.han === undefined ? primaryPlace.get(e.p) : null);
const st = e => e.s * 0x10000 + e.t;
// The (secondary, tertiary) pairs, most frequent first.
const stCount = new Map();
for (const e of allElements) stCount.set(st(e), (stCount.get(st(e)) ?? 0) + 1);
const palette = [...stCount.keys()].sort((a, b) => stCount.get(b) - stCount.get(a) || a - b);
const paletteIndex = new Map(palette.map((v, i) => [v, i]));

// --- Normalization data. ---
const lowestMark = 0x334;
const highestMark = 0x345;
const canonical = new Map();
const marks = [];
for (let cp = 0; cp <= 0x10ffff; cp++) {
  if (isSurrogate(cp) || isSyllable(cp)) continue;
  const d = nfd([cp]);
  if (!same(d, [cp])) {
    canonical.set(cp, d);
    continue;
  }
  if (!same(nfd([cp, lowestMark]), [cp, lowestMark]) || !same(nfd([highestMark, cp]), [highestMark, cp])) marks.push(cp);
}
const compareClasses = (a, b) => {
  if (!same(nfd([a, b]), [a, b])) return 1;
  if (!same(nfd([b, a]), [b, a])) return -1;
  return 0;
};
marks.sort((a, b) => compareClasses(a, b) || a - b);
const classRank = new Map();
{
  let current = 0;
  for (let i = 0; i < marks.length; i++) {
    if (i === 0 || compareClasses(marks[i - 1], marks[i]) !== 0) current++;
    classRank.set(marks[i], current);
  }
  for (const a of marks) {
    for (const b of marks) {
      if (compareClasses(a, b) !== Math.sign(classRank.get(a) - classRank.get(b))) throw new Error(`the ranks of ${hex(a)} and ${hex(b)}`);
    }
  }
}

// --- Encoding. ---
// Elements: the primary as a difference from the last primary written (Han references: their code
// point, flagged in the lowest bit), then the index of the (secondary, tertiary) pair.
function writeElements(out, ces, state) {
  for (const e of ces) {
    const p = finalPrimary(e);
    if (p === null) {
      out.num(e.han * 2 + 1);
    } else {
      out.num((p >= state.p ? (p - state.p) * 2 : (state.p - p) * 2 - 1) * 2);
      state.p = p;
    }
    out.num(paletteIndex.get(st(e)));
  }
}

const streams = {};
// Palette: count, then each pair.
{
  const s = new Stream();
  s.num(palette.length);
  for (const v of palette) s.num(v);
  streams.palette = s;
}
// The primaries: runs with the same difference from one to the next (the difference, how many).
{
  const s = new Stream();
  const runs = [];
  for (let i = 1; i < primaries.length; i++) {
    const difference = primaries[i] - primaries[i - 1];
    if (runs.at(-1)?.[0] === difference) runs.at(-1)[1]++;
    else runs.push([difference, 1]);
  }
  s.num(runs.length);
  for (const [difference, count] of runs) {
    s.num(difference);
    s.num(count);
  }
  streams.primaries = s;
}
// Canonical combining classes: runs of code points with the same rank (gap, length - 1, rank).
{
  const s = new Stream();
  const sorted = [...classRank.keys()].sort((a, b) => a - b);
  const runs = [];
  for (const cp of sorted) {
    const last = runs[runs.length - 1];
    if (last && last.end + 1 === cp && last.rank === classRank.get(cp)) last.end = cp;
    else runs.push({ start: cp, end: cp, rank: classRank.get(cp) });
  }
  s.num(runs.length);
  let end = -1;
  for (const r of runs) {
    s.num(r.start - end - 1);
    s.num(r.end - r.start);
    s.num(r.rank);
    end = r.end;
  }
  streams.ccc = s;
}
// Canonical decompositions (gap, length, code points).
{
  const s = new Stream();
  const sorted = [...canonical.keys()].sort((a, b) => a - b);
  s.num(sorted.length);
  let previous = -1;
  for (const cp of sorted) {
    s.num(cp - previous - 1);
    const d = canonical.get(cp);
    s.num(d.length);
    for (const x of d) s.num(x);
    previous = cp;
  }
  streams.nfd = s;
}
// Han: runs of code points with the same group (gap, length - 1, group difference).
{
  const s = new Stream();
  const sorted = [...hanGroup.keys()].sort((a, b) => a - b);
  const runs = [];
  for (const cp of sorted) {
    const last = runs[runs.length - 1];
    if (last && last.end + 1 === cp && last.group === hanGroup.get(cp)) last.end = cp;
    else runs.push({ start: cp, end: cp, group: hanGroup.get(cp) });
  }
  s.num(runs.length);
  let end = -1;
  let group = 0;
  for (const r of runs) {
    s.num(r.start - end - 1);
    s.num(r.end - r.start);
    s.signed(r.group - group);
    end = r.end;
    group = r.group;
  }
  streams.han = s;
}
// Single code points: runs (gap, (length - 1) * 2 + kind, then for kind 0 the number of elements
// and the elements every code point of the run has; for kind 1 one element whose primary grows by
// one from a code point to the next).
let singleCount = 0;
{
  const s = new Stream();
  const entries = [...singles.entries()].sort((a, b) => a[0] - b[0]);
  singleCount = entries.length;
  const sameElements = (a, b) => a.length === b.length && a.every((e, i) => finalPrimary(e) === finalPrimary(b[i]) && (finalPrimary(e) !== null || e.han === b[i].han) && st(e) === st(b[i]));
  const runs = [];
  for (const [cp, ces] of entries) {
    const last = runs[runs.length - 1];
    if (last && last.end + 1 === cp) {
      const lastCes = last.ces;
      const n = last.end - last.start;
      const increments = ces.length === 1 && lastCes.length === 1 && finalPrimary(ces[0]) !== null && finalPrimary(lastCes[0]) !== null &&
        finalPrimary(ces[0]) === finalPrimary(lastCes[0]) + n + 1 && st(ces[0]) === st(lastCes[0]);
      if ((last.kind === 1 || n === 0) && increments && finalPrimary(lastCes[0]) > 0) {
        last.kind = 1;
        last.end = cp;
        continue;
      }
      if (last.kind === 0 && sameElements(ces, lastCes)) {
        last.end = cp;
        continue;
      }
    }
    runs.push({ start: cp, end: cp, kind: 0, ces });
  }
  s.num(runs.length);
  let end = -1;
  const state = { p: 0 };
  for (const r of runs) {
    s.num(r.start - end - 1);
    s.num((r.end - r.start) * 2 + r.kind);
    if (r.kind === 0) s.num(r.ces.length);
    writeElements(s, r.ces, state);
    end = r.end;
  }
  streams.singles = s;
}
// Contractions (number of code points, code points, number of elements, elements), sorted.
let contractionCount = 0;
{
  const s = new Stream();
  const kept = [...contractions].sort((a, b) => {
    for (let i = 0; i < Math.min(a[0].length, b[0].length); i++) if (a[0][i] !== b[0][i]) return a[0][i] - b[0][i];
    return a[0].length - b[0].length;
  });
  contractionCount = kept.length;
  s.num(kept.length);
  const state = { p: 0 };
  for (const [cps, ces] of kept) {
    s.num(cps.length);
    for (const cp of cps) s.num(cp);
    s.num(ces.length);
    writeElements(s, ces, state);
  }
  streams.contractions = s;
}
// Prefixes (number of code points of the prefix, its code points, the code point, number of
// elements, elements).
{
  const s = new Stream();
  const kept = prefixed;
  for (const [, cps] of kept) if (cps.length !== 1) throw new Error('a prefix before a contraction');
  s.num(kept.length);
  const state = { p: 0 };
  for (const [prefix, cps, ces] of kept) {
    s.num(prefix.length);
    for (const cp of prefix) s.num(cp);
    s.num(cps[0]);
    s.num(ces.length);
    writeElements(s, ces, state);
  }
  streams.prefixes = s;
}

const out = [];
out.push('// Code generated by tools/gen_collation_table.mjs; DO NOT EDIT.');
out.push('');
out.push('module collation');
out.push('');
out.push(`// ICU's root collation of Node ${process.version} (ICU ${process.versions.icu}, CLDR ${process.versions.cldr}, Unicode ${process.versions.unicode}),`);
out.push(`// from ICU 78.3's FractionalUCA.txt: ${singleCount} code points, ${contractionCount} contractions, ${hanGroup.size} Han characters`);
out.push(`// in ${new Set(hanGroup.values()).size} groups of the radical-stroke order, ${primaries.length - 1} other primaries, ${palette.length} pairs of`);
out.push(`// secondary and tertiary weights; ${marks.length} combining marks in ${new Set(classRank.values()).size} classes, ${canonical.size} canonical decompositions.`);
out.push('');
out.push('// The lead byte of the primary of the first Han character.');
out.push(`const han_lead_byte = u32(0x${hanLeadByte.toString(16)})`);
out.push('// The secondary and tertiary weights that say nothing.');
out.push(`const common_st = u64(0x${(common * 0x10000 + common).toString(16).padStart(8, '0')})`);
for (const [name, s] of Object.entries(streams)) {
  out.push('');
  out.push(`const data_${name} = r'${s.toString()}'`);
}
process.stdout.write(out.join('\n') + '\n');
