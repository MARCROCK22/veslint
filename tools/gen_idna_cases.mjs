// Generates tests/idna_cases.json: the hosts Node's URL gives to domains that need UTS #46, for
// rules/idna.v (the idna_test.v part of rules/rules_test.v).
//
// - digests: every code point the tables of ada know, in the contexts below, as one FNV-1a of the
//   hosts of each block of code points (an invalid domain gives none);
// - cases: domains and their hosts (null for an invalid one): those of the files of the
//   web-platform-tests given (IdnaTestV2.json, toascii.json), and reproducible random ones over
//   code points that interact, with labels in Punycode, right and wrong.
//
// Node runs this script at development time only; veslint never runs Node.
//
// Usage: node tools/gen_idna_cases.mjs IdnaTestV2.json toascii.json
// (https://raw.githubusercontent.com/nodejs/node/v26.13.0/test/fixtures/wpt/url/resources/)
import fs from 'node:fs';
import path from 'node:path';

const hostOf = domain => {
  try {
    return new URL(`http://${domain}/`).hostname;
  } catch {
    return null;
  }
};

// Punycode (RFC 3492, section 6.3).
function punycode(text) {
  const points = [...text].map(c => c.codePointAt(0));
  let out = points.filter(cp => cp < 0x80).map(cp => String.fromCharCode(cp)).join('');
  let handled = out.length;
  const basic = handled;
  if (basic > 0) out += '-';
  let [n, delta, bias] = [128, 0, 72];
  const digit = d => String.fromCharCode(d < 26 ? d + 97 : d + 22);
  while (handled < points.length) {
    const m = Math.min(...points.filter(cp => cp >= n));
    delta += (m - n) * (handled + 1);
    n = m;
    for (const cp of points) {
      if (cp < n) delta++;
      if (cp !== n) continue;
      let q = delta;
      for (let k = 36; ; k += 36) {
        const t = k <= bias ? 1 : k >= bias + 26 ? 26 : k - bias;
        if (q < t) break;
        out += digit(t + ((q - t) % (36 - t)));
        q = Math.floor((q - t) / (36 - t));
      }
      out += digit(q);
      let d = handled === basic ? Math.floor(delta / 700) : delta >> 1;
      d += Math.floor(d / (handled + 1));
      let k = 0;
      for (; d > 455; k += 36) d = Math.floor(d / 35);
      bias = k + Math.floor((36 * d) / (d + 38));
      delta = 0;
      handled++;
    }
    delta++;
    n++;
  }
  return out;
}
if (punycode('münchen') !== 'mnchen-3ya' || hostOf('例え.テスト') !== `xn--${punycode('例え')}.xn--${punycode('テスト')}`) {
  throw new Error('punycode');
}

// The contexts of a code point; those after the first one leave out the inside of the big blocks of
// letters without anything of their own (test_idna_digests of rules_test.v has the same ones).
const contexts = [
  cp => cp,
  cp => `a${cp}b`,
  cp => `${cp}\u05d0`,
  cp => `\u05d0${cp}`,
  cp => `\u05d0${cp}1`,
  cp => `\u0660${cp}\u0627`,
  cp => `${cp}\u0301.${cp}`,
  cp => `\u0628${cp}\u200c${cp}\u0628`,
  cp => `${cp}\u200d`,
  cp => `é.xn--${punycode(cp)}`,
  cp => `é.xn--${punycode(`a${cp}\u05d0`)}`,
];
const plain = [[0x3400, 0x4dbf], [0x4e00, 0x9fff], [0xa000, 0xa48c], [0xac00, 0xd7a3], [0x12000, 0x123ff], [0x13000, 0x143ff], [0x17000, 0x18cff], [0x20000, 0x334ff]];
const blockSize = 1024;
const digests = [];
for (let block = 0x80; block < 0x33500; block += blockSize) blocks(block, Math.min(block + blockSize, 0x33500));
blocks(0xe0000, 0xe0200);
blocks(0x10ffc0, 0x110000);
function blocks(start, end) {
  const row = [];
  for (const [index, context] of contexts.entries()) {
    let h = 0x811c9dc5;
    for (let cp = start; cp < end; cp++) {
      if ((cp >= 0xd800 && cp <= 0xdfff) || (index > 0 && plain.some(([a, b]) => cp > a + 3 && cp < b - 3))) continue;
      for (const c of hostOf(context(String.fromCodePoint(cp))) ?? '!') h = Math.imul(h ^ c.charCodeAt(0), 0x01000193) >>> 0;
      h = Math.imul(h ^ 0x100, 0x01000193) >>> 0;
    }
    row.push(h.toString(16).padStart(8, '0'));
  }
  digests.push([start, end, ...row]);
}

const cases = new Map();
// The characters that end a host or are removed before it are of the URL parser, not of the domain.
const add = domain => {
  if (domain !== '' && domain.isWellFormed() && !/[\t\n\r/\\?#@:[\]]/.test(domain)) cases.set(domain, hostOf(domain));
};
for (const file of process.argv.slice(2)) {
  for (const item of JSON.parse(fs.readFileSync(file, 'utf8'))) if (typeof item === 'object') add(item.input);
}
let seed = 20261225;
const random = count => {
  seed = (Math.imul(seed, 1103515245) + 12345) >>> 0;
  return (seed >>> 8) % count;
};
const pick = list => list[random(list.length)];
const pool = [...'abz019-_AXßẞſςΣσİıKÅéÉüÜ\u0300\u0301\u0308\u0327\u0338\u0345\u00ad\u200b\u200c\u200d\u2060\ufeff\ufe0f\u034f\u180b',
  ...'אבגהוזח\u05b0\u05bc\u05be\u05f3ابةدرزسشعفقكل\u0640\u064b\u0651\u06cc\u06d2٠١٩۰۹\u0660\u06f0ܐܒܓߊߋ',
  ...'कखग\u093f\u094d\u0902০\u09cd\u0b4d\u0dca\u1039\u103a\u1714\u17d2ᠠᠡᢇ\u1886ꡀꡲ',
  ...'한글가각\u1100\u1161\u11a8漢字中文例え゛゜カガ\u3099\u309aー〇々。．｡㍿㌀№™½ⅷ⑩ＡｂＣ０９－．ﬁﬆ豈樂𝒶𝟗\u{1d165}\u{1f600}\u{e0100}\u{20000}\u{2f800}\u{10ffff}',
  ...'≠≮≯\u2028\u2024․‥…¨¯¸´\u037a\u0378\u0221\u0560\u10a0\u2132\u2183\uffff\ufffd\ufdd0\u06dd\u070f\u2ffb\u3164\u115f\u17b4𐠀𐤀𞤀𞤢\u{10a3f}\u{1107f}\u{11d45}'];
const label = () => Array.from({ length: 1 + random(4) }, () => pick(pool)).join('');
const encoded = () => {
  const text = label();
  const choice = random(4);
  const code = punycode(choice === 0 ? text : text.normalize('NFKC').toLowerCase());
  return `${pick(['xn--', 'xn--', 'XN--', 'ｘn--'])}${choice === 1 ? code.slice(0, -1) : choice === 2 ? code.toUpperCase() : code}`;
};
for (let n = 0; n < 12000; n++) {
  const labels = Array.from({ length: 1 + random(3) }, () => (random(4) === 0 ? encoded() : random(8) === 0 ? pick(['', 'a', '1', 'xn--', 'xn--a', 'xn--99999999', 'xn--a-é', '0x7f', '%c3%a9', '%ff']) : label()));
  add(labels.join(pick(['.', '.', '.', '。', '｡'])));
}
for (const size of [16380, 16381, 16382, 16383, 16384, 16385]) for (const start of ['é', 'e']) add(start.padEnd(size - (start === 'é' ? 1 : 0), 'a'));
add('é'.repeat(70));
add(`${'é.'.repeat(130)}a`);

const list = [...cases].filter(([domain]) => domain.length < 16000);
const long = [...cases].filter(([domain]) => domain.length >= 16000).map(([domain, host]) => [domain[0], domain.length, host === null ? null : host.length]);
const file = path.resolve(import.meta.dirname, '../tests/idna_cases.json');
fs.writeFileSync(file, `${JSON.stringify({ node: process.version, ada: process.versions.ada, digests, long, cases: list })}\n`);
console.log(`${digests.length} blocks in ${contexts.length} contexts, ${list.length} domains (${list.filter(item => item[1] === null).length} not valid), ${long.length} long ones`);
