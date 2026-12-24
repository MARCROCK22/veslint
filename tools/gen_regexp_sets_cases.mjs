// Generates tests/regexp_sets_cases.json for jsregexp/regexp_sets_test.v: for each pattern, its flags
// and text, whether `new RegExp(pattern, flags).test(text)` is true in the Node that runs this script
// (V8), for the `v` mode. Dev-time only: run `node tools/gen_regexp_sets_cases.mjs` after adding cases.
import fs from 'node:fs';
import path from 'node:path';

const letters = ['a', 'k', 'K', '\u212A', 's', 'S', '\u017F', 'z', 'Z', 'é', 'É', 'ß', 'ẞ', '1', '_', '-', '&', ' ', '😀', ''];
const patterns = [
  '^[a-z]$', '^[^a-z]$', '^[[a-z]--[aeiou]]$', '^[[a-z]--a]$', '^[\\p{L}--[a-z]]$', '^[\\p{L}--\\p{Lu}]$',
  '^[\\p{L}&&\\p{ASCII}]$', '^[\\p{L}&&[a-k]]$', '^[[a-c][x-z]]$', '^[^[a-c][x-z]]$', '^[^\\p{Lu}]$',
  '^\\P{Lu}$', '^\\p{Lu}$', '^[\\P{Lu}]$', '^[\\P{Ll}&&\\p{L}]$', '^\\w$', '^\\W$', '^[\\w--\\d]$', '^[^\\W]$',
  '^[\\q{a}]$', '^[\\q{ab|a|}]$', '^[\\q{ab|abc|k}x]$', '^[\\q{abc|ab}--\\q{ab}]$', '^[\\q{abc|ab}&&\\q{ab|c}]$',
  '^[\\q{ab|k}&&[k]]$', '^[\\-\\&]$', '^[\\b]$', '^[\\u{1F600}]$', '^[😀-😂]$', '^[\\x41-\\x5A]$', '[\\q{ab}]c', '(?<=[\\q{ab|c}])d',
  '^[\\s\\S]$', '^[]$', '^[^]$', '^(?i:[k])$', '^(?i:[\\q{ab}])$', '^[\\q{ab|cd}]{2}$', '^[a&b]$', '^[_\\-]$',
  '^\\p{ASCII}$', '^\\P{ASCII}$', '^[\\p{ASCII}]$', '^[\\P{ASCII}]$', '^[^\\p{ASCII}]$', '^[\\p{ASCII}k]$', '^[\\p{ASCII}--[k]]$',
  '^[\\p{Any}&&[k]]$', '^[\\p{Assigned}&&[k]]$', '^[\\q{k|s}]$', '^[\\q{K}]$', '^[^\\q{k}]$', '^[[k]--\\q{k}]$', '^[\\q{K}&&\\p{ASCII}]$',
];
const texts = [...letters, 'ab', 'AB', 'abc', 'ABC', 'aB', 'abc', 'abd', 'cd', 'cdd', 'abcd', 'b', 'c', 'x', 'X', '\b', '😁', '😂', '\n', 'Å', 'å', '\u212B', 'Ω', '\u2126'];
const cases = [];
for (const pattern of patterns) {
  for (const flags of ['v', 'iv']) {
    const re = new RegExp(pattern, flags);
    cases.push({ pattern, flags, matches: texts.map(text => Number(re.test(text))).join('') });
  }
}
const file = path.resolve(import.meta.dirname, '../tests/regexp_sets_cases.json');
fs.writeFileSync(file, JSON.stringify({ node: process.version, texts, cases }) + '\n');
console.log(`${cases.length} patterns with ${texts.length} texts`);
