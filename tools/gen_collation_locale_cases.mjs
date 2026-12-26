// Generates tests/collation_locale_cases.txt: what Node's Intl.Collator gives for the locales, for
// collation/collation_test.v.
//
// Two kinds of lines, with their fields after tabs:
// - `o`: an order. The locale, the step and the first one of the strings of tests/collation_cases.txt that
//   are in it, a digest of each eighth of the sorted strings, and the strings of the order alone (what the
//   locale orders in another way than the root), escaped as in collation_cases.txt. There is one for each
//   tailoring of ICU, and some with `kn` and `kf`.
//   The digest: FNV-1a (32 bits) of 2 * index + (1 when it is equal to the one before) of each string, the
//   strings of collation_cases.txt first.
// - `l`: a choice of the locale. The locales, with a space between them, and the language, the script and the
//   region of the one that was chosen, its collation, whether it is numeric and its order of the case; or
//   the message of the RangeError.
//
// Node runs this script at development time only; veslint never runs Node.
//
// Usage: tools/collation_dump.sh DIR && node tools/gen_collation_locale_cases.mjs DIR [all] > tests/collation_locale_cases.txt
// `all` takes many more strings and locales: for a check that is too long for each run of the tests.
import fs from 'node:fs';
import path from 'node:path';

if (process.versions.icu !== '78.3') throw new Error(`Node ${process.version} has ICU ${process.versions.icu}, not 78.3`);
const [dir, size] = process.argv.slice(2);
const all = size === 'all';
const step = all ? 5 : 90;
const ownStrings = all ? 100000 : 80;
const chosenLocales = all ? 100000 : 3000;

let state = 20261225;
const random = count => {
  state = (Math.imul(state, 1103515245) + 12345) >>> 0;
  return (state >>> 8) % count;
};
const pick = list => list[random(list.length)];

const text = points => points.map(cp => (cp >= 0x10000 ? String.fromCodePoint(cp) : String.fromCharCode(cp))).join('');
const unescape = s => s.replaceAll(/\\u\{([0-9a-f]+)\}/g, (_, h) => text([parseInt(h, 16)]));
const escape = s => {
  let out = '';
  for (const c of s) {
    const cp = c.codePointAt(0);
    const escaped = cp <= 0x20 || cp === 0x5c || (cp >= 0x7f && cp <= 0xa0) || (cp >= 0xd800 && cp <= 0xdfff) || cp === 0x2028 || cp === 0x2029 || cp === 0xfeff || cp === 0xfffe || cp === 0xffff;
    out += escaped ? `\\u{${cp.toString(16)}}` : c;
  }
  return out;
};

// --- The dump of ICU: the mappings of each tailoring that are not those of the root. ---
const selection = [];
const tailorings = [];
for (const line of fs.readFileSync(path.join(dir, 'collations.txt'), 'utf8').split('\n')) {
  const fields = line.split(' ');
  if (fields[0] === 'T') tailorings.push({ name: fields[2], mappings: new Map(), own: [] });
  else if (tailorings.length === 0) selection.push(fields);
  else if (fields[0] === 'C') {
    const t = tailorings.at(-1);
    const key = `${fields[1]} ${fields[2]} ${fields[3]}`;
    const elements = fields.slice(4).join(' ');
    t.mappings.set(key, elements);
    if (tailorings[0].mappings.get(key) !== elements) t.own.push(fields.slice(1, 4));
  }
}
const points = field => (field === '-' ? [] : field.split('.').map(h => parseInt(h, 16)));

// --- The orders. ---
const base = fs.readFileSync(path.resolve(import.meta.dirname, '../tests/collation_cases.txt'), 'utf8').split('\n').filter(l => l !== '' && !l.startsWith('#')).map(l => unescape(l.slice(1)));
const digitStarts = [0x30, 0x660, 0x966, 0xe50, 0x1d7ce, 0xff10];
const number = () => {
  const start = pick(digitStarts);
  const length = pick([1, 1, 2, 2, 3, 4, 5, 6, 7, 8, 9, 12, 13, 14, 15, 20, 31, 253, 254, 255, 256, 509]);
  const zeros = pick([0, 0, 0, 1, 2, 5, 254]);
  const digits = [];
  for (let i = 0; i < zeros; i++) digits.push(start);
  for (let i = 0; i < length; i++) digits.push(start + (random(3) === 0 ? 0 : random(10)));
  return digits;
};
const letters = [...'aAbBcCzZ éÉßłŁ-.,_/'].map(c => c.codePointAt(0));
// sortedPlaces is the places of the strings in order, with merges of its own, which collation_test.v does too:
// the order of ICU is not always one (with `kn`, `𝟎𝟎` and `𝟎` are equal to `0`, and not to each other), and
// then the result is that of the way to sort.
function sortedPlaces(strings, collator) {
  let places = strings.map((_, i) => i);
  for (let width = 1; width < places.length; width *= 2) {
    const merged = [];
    for (let start = 0; start < places.length; start += 2 * width) {
      const middle = Math.min(start + width, places.length);
      const end = Math.min(middle + width, places.length);
      let i = start;
      let j = middle;
      while (i < middle || j < end) merged.push(i < middle && (j === end || collator.compare(strings[places[i]], strings[places[j]]) <= 0) ? places[i++] : places[j++]);
    }
    places = merged;
  }
  return places;
}
const lines = [];
function order(locale, t) {
  const own = new Set();
  const mappings = t.own.length <= ownStrings / 2 ? t.own : Array.from({ length: ownStrings / 2 }, () => pick(t.own));
  for (const [cp, prefix, suffix] of mappings) {
    const whole = [...points(prefix), parseInt(cp, 16), ...points(suffix)];
    own.add(text(whole));
    const [other, , otherSuffix] = pick(mappings);
    const more = [parseInt(other, 16), ...points(otherSuffix)];
    // After and before others, with a mark in between, and with another case.
    switch (random(6)) {
      case 0: own.add(text([...whole, ...more])); break;
      case 1: own.add(text([pick(letters), ...whole, pick(letters)])); break;
      case 2: own.add(text([...whole.slice(0, 1), pick([0x300, 0x301, 0x323, 0x327, 0x308]), ...whole.slice(1)])); break;
      case 3: own.add(text(whole).toUpperCase()); break;
      case 4: own.add(text(whole).toLowerCase()); break;
      default: own.add(text([...whole, pick([0x300, 0x301, 0x323, 0x327, 0x308]), ...more]));
    }
  }
  if (/-u-.*(?:kn|kf)/.test(locale)) {
    for (let i = 0; i < (all ? 5000 : 60); i++) own.add(text([...(random(3) === 0 ? [pick(letters)] : []), ...number(), ...(random(3) === 0 ? [pick(letters), ...number()] : [])]));
  }
  const first = lines.length % step;
  const strings = [...base.filter((_, i) => i % step === first), ...own];
  const collator = new Intl.Collator(locale);
  const sorted = sortedPlaces(strings, collator);
  const eighth = Math.ceil(sorted.length / 8);
  const digests = [];
  for (let start = 0; start < sorted.length; start += eighth) {
    let digest = 0x811c9dc5;
    for (let i = start; i < Math.min(start + eighth, sorted.length); i++) {
      const equal = i > 0 && collator.compare(strings[sorted[i - 1]], strings[sorted[i]]) === 0;
      digest = Math.imul(digest ^ (sorted[i] * 2 + (equal ? 1 : 0)), 16777619) >>> 0;
    }
    digests.push(digest.toString(16).padStart(8, '0'));
  }
  lines.push(['o', locale, step, first, digests.join(' '), ...[...own].map(escape)].join('\t'));
}
// The first locale and type of each tailoring, of those that Node says it takes if there is one.
const localeOf = new Map();
const taken = new Set();
for (const [kind, tag, ...types] of selection) {
  if (kind !== 'S') continue;
  for (const entry of types) {
    const [type, index] = entry.split(':');
    if (taken.has(Number(index))) continue;
    const locale = type === 'standard' ? tag : `${tag}-u-co-${type}`;
    const { collation } = new Intl.Collator(locale).resolvedOptions();
    if (collation === (type === 'standard' ? 'default' : type)) taken.add(Number(index));
    else if (localeOf.has(Number(index))) continue;
    else process.stderr.write(`${locale} has the collation ${collation}\n`);
    localeOf.set(Number(index), locale);
  }
}
for (const [i, t] of tailorings.entries()) {
  if (!localeOf.has(i)) {
    // Of the types that are asked for with another option than `co`.
    process.stderr.write(`no locale has ${t.name}\n`);
    continue;
  }
  order(localeOf.get(i), t);
}
const byLocale = new Map([...localeOf].map(([i, locale]) => [locale, tailorings[i]]));
for (const locale of ['en-u-kn', 'en-u-kf-upper', 'en-u-kf-lower', 'en-u-kn-kf-upper', 'da-u-kf-false', 'da-u-kf-lower', 'da-u-kn', 'fr-CA-u-kn-kf-upper', 'th-u-kn', 'th-u-kf-upper', 'ja-u-kf-lower-kn', 'zh-u-co-stroke-kn', 'de-u-co-phonebk-kf-upper', 'ar-u-kn', 'ko-u-kn']) {
  const name = locale.replace(/-u-.*/, '') + (/-co-\w+/.exec(locale) ? `-u${/-co-\w+/.exec(locale)[0]}` : '');
  order(locale, byLocale.get(name) ?? tailorings[0]);
}

// --- The choices of a locale. ---
const unique = list => [...new Set(list)];
const supported = selection.filter(f => f[0] === 'S').map(f => f[1].split('-'));
const languages = unique(supported.map(s => s[0]));
const scripts = unique([...supported.flatMap(s => s.filter(p => /^[A-Z][a-z]{3}$/.test(p))), 'Latn', 'Cyrl', 'Hans', 'Hant', 'Zzzz', 'Qaai', 'Jpan', 'Kore', 'Hira', 'Armn']);
const regions = unique([...supported.flatMap(s => s.filter(p => /^(?:[A-Z]{2}|\d{3})$/.test(p))), ...'GB US AT CH CA LU MX NG AF UA IN TR DE BA HR SI ME RS MO TW AN BU CS DD FX NT PC PU PZ QU RH SU TP UK VD YD YU YE XA XB XC ZZ 172 200 532 582 736 810 830 840 890 891 958 EU EZ UN'.split(' ')]);
const metadata = fs.readFileSync(path.join(dir, 'metadata.txt'), 'utf8');
const aliases = [...metadata.slice(metadata.indexOf('\n        language{'), metadata.indexOf('\n        script{')).matchAll(/\n {12}(\w+)\{/g)].map(m => m[1].replaceAll('_', '-'));
const knownLanguages = unique(selection.filter(f => f[0] === 'l').map(f => f[1].split('-')[0]).filter(l => l !== 'und'));
const variants = 'posix valencia 1901 1996 fonipa scotland oxendict hepburn heploc alalc97 arevela arevmda aaland polytoni polyton tarask rozaj nedis psaccent psbidi pscrack 1abc abcde12 saaho'.split(' ');
const types = unique([...selection.filter(f => f[0] === 'S').flatMap(f => f.slice(2).map(e => e.split(':')[0])), 'search', 'standard', 'ducet', 'phonebook', 'direct', 'reformed', 'searchjl', 'gb2312', 'big5han']);
const letter = () => String.fromCharCode(97 + random(26));
const word = length => Array.from({ length }, letter).join('');
function unicodeExtension() {
  const parts = ['u'];
  if (random(12) === 0) parts.push(pick(['attr', 'abc', 'foo12']));
  for (let i = 0, n = 1 + random(3); i < n; i++) {
    switch (random(8)) {
      case 0: case 1: case 2: parts.push('co', pick(types)); break;
      case 3: case 4: parts.push('kn', ...pick([[], ['true'], ['false'], ['yes'], ['no'], ['abc'], ['true', 'abc']])); break;
      case 5: case 6: parts.push('kf', ...pick([[], ['upper'], ['lower'], ['false'], ['true'], ['no'], ['upper', 'abc']])); break;
      default: parts.push(...pick([['va', 'posix'], ['va', 'posix'], ['nu', 'latn'], ['ks', 'level1'], ['kr', 'digit', 'latn'], ['ka', 'shifted'], ['kb'], ['rg', 'uszzzz'], ['va', 'other'], ['a1'], ['ab', 'c'], ['1a', 'xyz']]));
    }
  }
  return parts;
}
function locale() {
  const parts = [];
  const kind = random(20);
  if (kind < 9) parts.push(pick(languages));
  else if (kind < 11) parts.push(...pick(supported));
  else if (kind < 13) parts.push(pick(aliases));
  else if (kind < 16) parts.push(pick(knownLanguages));
  else if (kind < 17) parts.push(word(2 + random(2)));
  else if (kind < 18) parts.push('und');
  else if (kind < 19) parts.push(pick(['en', 'en', 'zh', 'sr', 'ar', 'es', 'pt', 'fa', 'yue', 'de', 'nb', 'no', 'fil', 'tl', 'mo', 'sh', 'iw', 'in']));
  else parts.push(pick(['x', 'i', 'a', word(4), word(5), word(8), word(9), 'C', 'en1', '', 'root', '12']));
  if (random(4) === 0) parts.push(pick(scripts));
  if (random(5) < 2) parts.push(pick(regions));
  for (let i = random(10) === 0 ? 1 + random(2) : 0; i > 0; i--) parts.push(pick(variants));
  if (random(12) === 0) parts.push(...pick([['t', 'en'], ['t', 'en', 'latn', 'us', 'fonipa'], ['t', 'k0', 'dvorak'], ['t', 'en', 'h0', 'hybrid'], ['t'], ['t', 'k0'], ['t', 'abcd'], ['t', 'en', 'foo'], ['a', 'foo'], ['a', 'b', 'cc'], ['0', 'ab'], ['b']]));
  if (random(3) === 0) parts.push(...unicodeExtension());
  if (random(25) === 0) parts.push(...pick([['x', 'foo'], ['x'], ['x', 'a', 'b'], ['x', 'lvariant', 'foobar'], ['x', 'lvariant'], ['x', 'lvariant', 'posix'], ['x', 'a', 'lvariant', '1abc', 'foobar'], ['x', 'u', 'co', 'trad'], ['u', 'kn']]));
  let tag = parts.join('-');
  switch (random(24)) {
    case 0: tag = tag.toUpperCase(); break;
    case 1: tag = tag.toLowerCase(); break;
    case 2: tag = pick([`${tag}-`, tag.replace('-', '_'), tag.replace('-', '--'), `-${tag}`, `${tag}é`, `${tag}*`, tag.slice(0, -1)]); break;
    default:
  }
  return tag;
}
const chosen = new Set(['', 'en-US', 'xx de', 'xx yy', 'sh', 'cnr', 'swc', 'prs', 'tnf', 'drw', 'zh-min', 'zh-min-nan', 'i-klingon', 'art-lojban', 'sgn-BR', 'zh-cmn-Hans', 'en-GB-oed', 'x-foo', 'i-default', 'cel-gaulish']);
for (const language of [...languages, ...aliases]) chosen.add(language);
for (const parts of supported) chosen.add(parts.join('-'));
while (chosen.size < chosenLocales) chosen.add(Array.from({ length: pick([1, 1, 1, 2, 2, 3, 4]) }, locale).join(' '));
for (const list of chosen) {
  let result;
  try {
    const { locale, collation, numeric, caseFirst } = new Intl.Collator(list.split(' ')).resolvedOptions();
    const [, ...own] = /^([a-z]+)(?:-([A-Z][a-z]{3}))?(?:-([A-Z]{2}|\d{3}))?(?:-|$)/.exec(locale);
    result = `${own.filter(Boolean).join('-')} ${collation} ${numeric} ${caseFirst}`;
  } catch (error) {
    if (!(error instanceof RangeError)) throw error;
    result = error.message;
  }
  lines.push(`l\t${list}\t${result}`);
}
process.stdout.write([
  '# Generated by tools/gen_collation_locale_cases.mjs; DO NOT EDIT.',
  `# Node ${process.version} (ICU ${process.versions.icu}, CLDR ${process.versions.cldr}, Unicode ${process.versions.unicode}).`,
  ...lines,
].join('\n') + '\n');
