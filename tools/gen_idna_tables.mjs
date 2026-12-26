// Generates rules/idna_data.v: the tables of UTS #46 that rules/idna.v (the domain to ASCII of the
// URL Standard) reads, taken from the ones of ada, the URL parser of Node, so that they are the
// same: the status and the mapping of each code point, the bidirectional classes, the combining
// marks, what its normalization does not know and the joining types of the ContextJ rules.
//
// ada.cpp holds them in a raw DEFLATE blob (namespace ada::idna::table_blob) and, the joining types
// and the viramas, in four arrays of is_label_valid.
//
// Node runs this script at development time only; veslint never runs Node.
//
// Usage: node tools/gen_idna_tables.mjs ada.cpp > rules/idna_data.v && v fmt -w rules/idna_data.v
// (ada.cpp: https://raw.githubusercontent.com/nodejs/node/v26.13.0/deps/ada/ada.cpp)
import fs from 'node:fs';
import zlib from 'node:zlib';
import { Stream, writeRanges } from './packed.mjs';

const source = fs.readFileSync(process.argv[2], 'utf8');
const blobSource = source.slice(source.indexOf('namespace ada::idna::table_blob {'), source.indexOf('}  // namespace ada::idna::table_blob'));
const constant = name => {
  const m = new RegExp(`constexpr (?:size_t|uint32_t) ${name} =\\s*(0x[0-9a-fA-F]+|\\d+)`).exec(blobSource);
  if (!m) throw new Error(`no ${name} in ada.cpp`);
  return Number(m[1]);
};
const bytes = (() => {
  const at = blobSource.search(/\bcompressed\[/);
  const body = blobSource.slice(blobSource.indexOf('{', at) + 1, blobSource.indexOf('}', at));
  return Uint8Array.from(body.match(/0x[0-9a-fA-F]+|\d+/g), Number);
})();
if (bytes.length !== constant('compressed_size')) throw new Error(`${bytes.length} compressed bytes`);
const blob = zlib.inflateRawSync(bytes);
if (blob.length !== constant('uncompressed_size') || zlib.crc32(blob) !== constant('uncompressed_crc32')) throw new Error('bad blob');
const section = (name, width) => {
  const at = constant(`off_${name}`);
  const count = constant(`count_${name}`);
  return i => {
    if (!(i >= 0 && i < count)) throw new Error(`${name}[${i}]`);
    if (width === 8) return blob.readBigUInt64LE(at + i * 8);
    return width === 4 ? blob.readUInt32LE(at + i * 4) : width === 2 ? blob.readUInt16LE(at + i * 2) : blob[at + i];
  };
};

// --- The status of each code point (idna_lookup). ---
// Below 0x33480 two levels of blocks of 64 code points; U+E0100..U+E01EF are ignored, and the
// others disallowed: rules/idna.v writes these two.
const limit = 0x33480;
if (!new RegExp(`0x0*${limit.toString(16)}\\b`, 'i').test(source)) throw new Error('the limit of the table changed');
const stage1 = section('idna_stage1', 2);
const stage2 = section('idna_stage2', 2);
const boolBlocks = section('idna_bool_blocks', 8);
const mappings = section('idna_utf8_mappings', 1);
if (constant('count_idna_stage1') !== limit / 64) throw new Error('the size of stage 1');
const status = cp => {
  const block = stage1(cp >> 6);
  if (block & 0x8000) return (boolBlocks(block & 0x7fff) >> BigInt(cp & 63)) & 1n ? 'valid' : 'disallowed';
  const value = stage2(block + (cp & 63));
  if (value === 0xffff) return 'valid';
  if (value === 0xfffe) return 'disallowed';
  if (value === 0) return 'ignored';
  const text = [];
  for (let i = value; mappings(i) !== 0; i++) text.push(mappings(i));
  return [...Buffer.from(text).toString('utf8')].map(c => c.codePointAt(0));
};
// Runs: `n` code points of a kind. A `sequence` maps to consecutive code points, `pairs` are a code
// point that maps to the next one, which is valid; a `text` is one code point and its mapping.
const kinds = ['valid', 'disallowed', 'ignored', 'sequence', 'pairs', 'text'];
const all = Array.from({ length: limit }, (_, cp) => status(cp));
const isOne = s => Array.isArray(s) && s.length === 1;
const runs = [];
for (let cp = 0; cp < limit;) {
  const s = all[cp];
  let n = 1;
  if (typeof s === 'string') {
    while (cp + n < limit && all[cp + n] === s) n++;
    runs.push({ kind: s, n });
    cp += n;
    continue;
  }
  if (s.length === 0) throw new Error('an empty mapping');
  if (!isOne(s)) {
    runs.push({ kind: 'text', n: 1, text: s });
    cp++;
    continue;
  }
  while (isOne(all[cp + n]) && all[cp + n][0] === s[0] + n) n++;
  let pairs = 0;
  while (isOne(all[cp + 2 * pairs]) && all[cp + 2 * pairs][0] === cp + 2 * pairs + 1 && all[cp + 2 * pairs + 1] === 'valid') pairs++;
  if (pairs > n) {
    runs.push({ kind: 'pairs', n: pairs });
    cp += 2 * pairs;
  } else {
    runs.push({ kind: 'sequence', n, text: [s[0]] });
    cp += n;
  }
}
const statuses = new Stream();
statuses.num(runs.length);
let last = 0;
for (const { kind, n, text } of runs) {
  statuses.num((n - 1) * kinds.length + kinds.indexOf(kind));
  if (kind === 'text') statuses.num(text.length);
  for (const cp of text ?? []) {
    statuses.signed(cp - last);
    last = cp;
  }
}

// --- Ranges. ---
const directions = /enum direction : uint8_t \{([^}]*)\}/.exec(source)[1].split(',').map(name => name.trim());
const dirStart = section('dir_start', 4);
const dirFinal = section('dir_final', 4);
const dirValue = section('dir_value', 1);
const bidi = Array.from({ length: constant('count_dir_start') }, (_, i) => [dirStart(i), dirFinal(i), dirValue(i)]);
const combining = section('combining_flat', 4);
const marks = Array.from({ length: constant('count_combining_flat') / 2 }, (_, i) => [combining(2 * i), combining(2 * i + 1)]);
const validity = source.slice(source.indexOf('bool is_label_valid(const std::u32string_view label) {'));
const joining = name => {
  const m = new RegExp(`constexpr static uint32_t ${name}\\[\\] = \\{([^}]*)\\}`).exec(validity);
  return m[1].match(/0x[0-9a-fA-F]+/g).map(Number).map(cp => [cp, cp]);
};

// --- The normalization. ---
// ada's tables are of an older Unicode than the ones of String.prototype.normalize, which veslint
// has already: the code points that only the newer one reorders, decomposes or composes, which
// ada leaves as they are.
const classIndex = section('ccc_index', 1);
const classBlock = section('ccc_block', 1);
const hasClass = cp => classBlock(classIndex(cp >> 8) * 256 + (cp & 255)) !== 0;
const decompositionIndex = section('decomposition_index', 1);
const decompositionBlock = section('decomposition_block', 2);
const decomposes = cp => {
  if (cp >= 0xac00 && cp < 0xac00 + 11172) return true;
  const at = decompositionIndex(cp >> 8) * constant('decomposition_block_cols') + (cp & 255);
  return (decompositionBlock(at + 1) >> 2) > (decompositionBlock(at) >> 2) && (decompositionBlock(at) & 1) === 0;
};
const inert = new Set();
for (let cp = 0; cp < 0x110000; cp++) {
  if (cp >= 0xd800 && cp <= 0xdfff) continue;
  const c = String.fromCodePoint(cp);
  const text = c.normalize('NFD');
  if (text !== c) {
    if (!decomposes(cp)) {
      inert.add(cp);
      inert.add(text.codePointAt(0));
    }
    continue;
  }
  // A mark goes after one of a lower class (U+0334 has the lowest) and before one of a higher.
  const isMark = (c + '\u0334').normalize('NFD') !== c + '\u0334' || ('\u0345' + c).normalize('NFD') !== '\u0345' + c;
  if (isMark && !hasClass(cp)) inert.add(cp);
}

const out = [];
out.push('// Code generated by tools/gen_idna_tables.mjs; DO NOT EDIT.', '', 'module rules', '');
out.push(`// The tables of UTS #46 of ada ${/#define ADA_VERSION "([^"]+)"/.exec(source)?.[1] ?? process.versions.ada} (Node ${process.version}), for idna.v, which reads them.`);
out.push(`// The code points below idna_limit: ${runs.length} runs (${all.filter(s => s === 'valid').length} valid ones, ${all.filter(Array.isArray).length} with a mapping).`, '');
out.push(`const idna_limit = u32(0x${limit.toString(16)})`, '');
out.push(`const idna_statuses = r'${statuses}'`, '');
out.push(`// The bidirectional classes: ${directions.map((name, i) => `${i} ${name}`).join(', ')}.`);
out.push(`const idna_directions = r'${writeRanges(bidi, true)}'`, '');
out.push(`const idna_combining_marks = r'${writeRanges(marks)}'`, '');
out.push(`// The code points that ada's normalization, of an older Unicode, leaves as they are (${inert.size}).`);
out.push(`const idna_inert = r'${writeRanges([...inert].sort((a, b) => a - b).map(cp => [cp, cp]))}'`, '');
for (const [name, constantName] of [['virama', 'viramas'], ['R', 'joining_right'], ['L', 'joining_left'], ['D', 'joining_dual']]) {
  out.push(`const idna_${constantName} = r'${writeRanges(joining(name))}'`, '');
}
process.stdout.write(out.join('\n'));
