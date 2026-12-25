// Generates tests/regexp_error_cases.json for jsregexp/regexp_error_test.v: the reason V8 gives
// (`Unterminated group`) for many patterns, '' for the ones it takes. Some are of a list, one or more
// for each error of V8's parser, and the others are made of its tokens at random (always the same).
// Dev-time only: run `node tools/gen_regexp_error_cases.mjs [<output>]`.
import fs from 'node:fs';
import path from 'node:path';

const listed = ['(', ')', '(?', '(?<', '(?<a', '(?<a>', '(?<a>x', '(?:', '(?=', '(?<=', '(?<=a)*', '(?=a)*', '(?=a){2}', '^*', '^{2}', '^{', '\\b+', 'a{', 'a{1', 'a{1,', 'a{,2}', 'a{2,1}', '{1}', '{', '}', ']', '*', 'a**', 'a{1}{2}', '\\', '[', '[a', '[\\', '[b-a]', '[a-\\d]', '\\1', '\\8', '\\01', '\\08', '\\x', '\\x1', '\\u', '\\u{', '\\u{110000}', '\\c', '\\c1', '\\a', '\\-', '\\k', '\\k<', '\\k<a', '\\k<a>', '\\k<a>(?<b>x)', '\\k(?<b>x)', '\\k<1>(?<b>x)', '(?<a>x)(?<a>y)', '(?<1>x)', '(?<>x)', '(?<a\\u>x)', '(?a)', '(?a:x)', '(?i)', '(?i', '(?i:', '(?ii:x)', '(?i-i:x)', '(?i--m:x)', '(?-:x)', '(?-x)', '(?i-:x)', '(?ix:x)', '(?-', '(?i-', '(?>x)', '\\p', '\\p{', '\\p{x}', '\\p{L', '\\p{L=', '\\p{Script=x}', '\\p{sc=Latn}', '\\pL', '\\P{RGI_Emoji}', '\\p{RGI_Emoji}', '[\\p]', '[\\p{x}]', '[\\1]', '[\\8]', '[\\c]', '[\\a]', '[\\-]', '[\\k]', '[\\k](?<a>x)', '[\\u]', '[\\x]', '[\\00]', '[\\0]', '[\\01]', '[^\\p{RGI_Emoji}]', '[^\\q{ab}]', '[\\q]', '[\\q{]', '[\\q{a]', '[\\q{\\a}]', '\\q', '[(]', '[a--b]', '[a&&b]', '[a&&&b]', '[a--b--]', '[a--]', '[a&&]', '[--a]', '[&&a]', '[a--b&&c]', '[a&&b--c]', '[ab--c]', '[a--bc]', '[a-b--c]', '[a--b-c]', '[a-]', '[-a]', '[a-[b]]', '[[a]-b]', '[[a]', '[[a', '[a!!b]', '[!!]', '[a|b]', '[{]', '[/]', '[\\w-a]', '[a-\\w]', '[\\q{a}-b]', '[a-\\q{b}]', '[b-a-c]', '[a&&b', '[a--b', 'x)', '(x))', 'a|*', '(*)', '(|*)', '(?:*)', 'a{99999999999999999999,1}', '\\u{', '\\ud83d', '[\\b-a]', '[\\B]', '\\9', '[\\9]', '(?<𝒜', '(?<a>(?<a>x))', 'a???', 'a+*', '(?!a)+', '(?<!a)+', '(?<!a){1}', '(?<!a){', '$*', '\\B{1}', '\\B{', '^{,1}', '^{1,', '[z-a', '[\\d-z', '(?imsx:a)', '(?i-m', '(?i-m)', '(?i-mm:a)', '(?--i:a)', '\\c_', '[\\c_]', '[\\c1]', '[\\c*]', '\\p{ASCII', '\\p{=}', '\\p{gc=}', '\\p{gc}', '\\p{Any=Y}', '\\p{a b}', '(?<a b>x)', '(?< a>x)', '(?<a>', '\\k<a', '\\k<a>(?<a', '\\k<a>(?<a>', '[a-', '[a-\\', '[\\d-\\', '(?<a>x)|(?<a>y)', '[]', '[^]', '[^', '[&&]', '[a&]', '[a&&&&b]', '[a---b]', '[a----b]', '[\\q{a|b', '[\\q{a|bc}--a]', '[^[a]--\\q{ab}]', '[^\\q{ab}--a]', '[^\\q{ab}&&a]', '[^a&&\\q{ab}]'];
const tokens = ['a', 'b', '1', '0', ',', '(', ')', '(?:', '(?=', '(?!', '(?<=', '(?<!', '(?<a>', '(?<b>', '(?i:', '(?-s:', '(?i-', '[', '[^', ']', '{', '}', '{1}', '{2,1}', '{1,', '*', '+', '?', '|', '^', '$', '\\', '\\1', '\\2', '\\8', '\\0', '\\k', '\\k<a>', '\\k<', '\\u', '\\u{', '\\u{61}', '\\x', '\\x41', '\\c', '\\cA', '\\d', '\\b', '\\B', '\\-', '\\p{L}', '\\p{', '\\P{RGI_Emoji}', '\\q{', '\\q{ab}', '-', '--', '&&', '&', '!!', '<', '>', ':', '=', 'k'];
let seed = 20261225;
const random = n => {
  seed = (Math.imul(seed, 1103515245) + 12345) >>> 0;
  return Math.floor((seed / 2 ** 32) * n);
};
const made = [];
for (let i = 0; i < 1500; i++) made.push(Array.from({ length: 1 + random(6) }, () => tokens[random(tokens.length)]).join(''));
// In a class, where most of the errors of the `v` mode are.
for (let i = 0; i < 700; i++) made.push('[' + Array.from({ length: 1 + random(5) }, () => tokens[random(tokens.length)]).join('') + ']');
const cases = [];
for (const pattern of new Set([...listed, ...made])) {
  const reasons = ['', 'u', 'v'].map(flags => {
    try {
      new RegExp(pattern, flags);
      return '';
    } catch (error) {
      const start = `Invalid regular expression: /${pattern}/${flags}: `;
      if (!error.message.startsWith(start)) throw error;
      return error.message.slice(start.length);
    }
  });
  if (reasons.some(Boolean)) cases.push([pattern, ...reasons]);
}
const root = path.resolve(import.meta.dirname, '..');
const output = process.argv[2] ?? path.join(root, 'tests/regexp_error_cases.json');
fs.writeFileSync(output, '[\n' + cases.map(item => JSON.stringify(item)).join(',\n') + '\n]\n');
console.log(`${cases.length} patterns, ${new Set(cases.flatMap(item => item.slice(1))).size - 1} errors`);
