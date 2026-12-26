// tools/gen_selector_error_cases.mjs [SEED [COUNT]] > tests/selector_error_cases.json: selectors esquery
// 1.7.0 does not parse, with the place and the message of its error: every one a list of selectors gives
// with a character taken out, put in or put in the place of another, or cut short. Each case is
// [selector, offset, message], the offset -1 when the error has none (a regular expression that is none).
// esquery/esquery_test.v reads them. It needs build/eval/spider-byte/node_modules.
import { createRequire } from 'node:module';
import path from 'node:path';

const esquery = createRequire(path.join(import.meta.dirname, '../build/eval/spider-byte/node_modules/x.js'))('esquery');
let state = Number(process.argv[2] ?? 1);
const count = Number(process.argv[3] ?? 400);
const below = n => {
  state = (Math.imul(state, 1103515245) + 12345) >>> 0;
  return Math.floor(state / 65536) % n;
};

const selectors = [
  '*', 'Identifier', '#Identifier', ':function', 'A > B', 'A  B', 'A + B ~ C', '!A > B', ' A , B ', '.params.0', 'A.key > B:exit',
  '[name]', '[ callee.name = "x" ]', "[a!='b\\'c']", '[a="x\\"y"]', '[a>=2.5]', '[a<.5]', '[a=b.c]', '[a=type(string)]', '[a!= type( x ) ]',
  '[a=/^b[^\\]c]\\/d/iu]', '[a!=/x/]', ':not(A, B > C)', ':matches(A,B)', ':is( A )', ':has(> A, ~ B, C)', ':first-child', ':last-child',
  ':nth-child(2)', ':nth-last-child( 13 )', 'A[b][c="d"]:not(:first-child).body > *',
];
const pieces = [...' "\'()[]{}/\\.,:#!=<>~+*-|1a', '\n', '\t', '\0', '\x0b', '\x1f', '\x7f', 'é', '😀', ':not(', ':nth-child(', '[a=', 'type(', '/i'];
const cases = new Map();
const add = selector => {
  if (cases.has(selector)) return;
  try {
    esquery.parse(selector);
  } catch (error) {
    // The half of a character is printed as U+FFFD.
    cases.set(selector, [selector, error.location?.start.offset ?? -1, error.message.toWellFormed()]);
  }
};
for (const selector of ['(', '/(/', '[a=/(/]', '[a=/(/', '[a=/(/] )', '[', '[]', '"', '[a="', '[a="\\', "[a='\\", '[a=/', '[a=/x\\', '[a=/[', '[a=/[]', '!', '>', 'A >', 'A,', ':', '::x', '.', '..a', '#', '##a', ':nth-child()', ':nth-child(-1)', ':not()', 'a"', '\\']) add(selector);
while (cases.size < count) {
  let text = [...selectors[below(selectors.length)]];
  for (let n = 1 + below(2); n > 0; n--) {
    const at = below(text.length + 1);
    const how = below(4);
    if (how === 0) text = text.slice(0, at);
    else text.splice(at, how === 1 ? 0 : 1, ...(how === 3 ? [] : [pieces[below(pieces.length)]]));
    if (text.length === 0) break;
  }
  add(text.join('').toWellFormed());
}
console.log('[\n' + [...cases.values()].map(item => JSON.stringify(item)).join(',\n') + '\n]');
