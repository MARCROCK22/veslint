// Generates tests/static_value_cases.json for the static_value_test.v part of rules/rules_test.v: what getStaticValue of
// @eslint-community/eslint-utils (the one typescript-eslint's rules call) gives for each
// expression statement of a TypeScript source, asked from a rule that ESLint runs with
// typescript-eslint's parser, like the ported rules do (`getStaticValue(node, globalScope)`).
// The expected values are eslint-utils' own answers, not a reading of its code.
//
// ESLint runs once per environment, in fresh processes with their time zones and locales: a value
// that is not the same in all of them is written with the one of each. The expected values are the
// ones of the Node of rules/static_builtin_table.v: run this script with it.
//
// Node runs this script at development time only.
//
//   node tools/gen_static_value_cases.mjs                      writes tests/static_value_cases.json
//   node tools/gen_static_value_cases.mjs --random N SEED FILE N random statements in FILE, for
//                                                              STV_CASES=FILE of the V test
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { execFile } from 'node:child_process';
import { createRequire } from 'node:module';
import { promisify } from 'node:util';
import vm from 'node:vm';
import {
  builtinName,
  builtinObjects,
  callAllowedNames,
  callPassThroughNames,
  eslintUtilsPath,
  eslintUtilsVersion,
  root,
  symbolName,
} from './js_builtins.mjs';

// The packages of the reference ESLint (tests/eval_spider_byte.sh installs them).
const reference = createRequire(path.join(root, 'build/eval/spider-byte/package.json'));

const isProbe = process.argv[2] === '--probe';
const random = process.argv[2] === '--random';

// ---------------------------------------------------------------------------------------------
// The source: declarations, then one `(expression);` statement per line.

// What eslint-utils evaluates and veslint does not give the same value to (rules/static_value.v). A
// statement written under one of them may differ in veslint, `clock` only in the value and not in its
// type; under none, veslint's value must be eslint-utils'. The static_value_test.v part of
// rules/rules_test.v checks both, and that each limit still holds.
const limits = {
  clock: 'what each evaluation gives another value to: the time (`Date()`, `new Date()`) and Math.random',
  locale: 'the functions whose result depends on the language of the machine (toLocaleString)',
  source: 'Function with a text, which compiles it (only another builtin function calls it)',
};

const chainLength = 130;
const declarations = String.raw`const one = 1;
const text = 'key';
const list = [1, 2];
const record = { k: 'v', n: 2 };
const regexp = /re/g;
const sum = one + 1;
const chain = sum;
let neverWritten = 'n';
let reassigned = 1;
reassigned = 2;
let updated = 1;
updated++;
let nonNullUpdated = 1;
nonNullUpdated!++;
let castAssigned = 1;
(castAssigned as number) = 2;
var dup = 1;
var dup = 2;
let uninitialized;
const { destructured } = { destructured: 1 };
const pushed = [1];
pushed.push(2);
const sorted = [1];
sorted['sort']();
const member = { a: [1] };
member.a.length = 0;
const optional = [1];
optional?.push(2);
const chained = { a: 1 };
(chained?.a, 0);
const self = self;
const cycleA = cycleB;
const cycleB = cycleA;
function declared() {}
class Klass {}
declare const ambient: string;
const shadow = 'outer';
function inner(param: number) {
  const shadow = 'inner';
  return [param, shadow];
}
const map = new Map<unknown, unknown>([[1, 'one'], ['k', [2]], [NaN, 0]]);
const set = new Set<unknown>([1, 'a', 1, -0]);
const written = new Map<unknown, unknown>();
written.set('a', 1);
const added = new Set<unknown>();
added.add(1);
const cleared = new Map([[1, 2]]);
cleared.clear();
const assigned = new Map<unknown, unknown>();
(assigned as any).extra = 1;
const nullKey = [1];
nullKey[ambient]();
const __proto__ = 1;
const deep0 = 1;
${Array.from({ length: chainLength }, (_, i) => `const deep${i + 1} = deep${i};`).join('\n')}
`;

// Declarations that the sections below add; an expression statement among them may be written
// under a limit too.
let moreDeclarations = '';
const declaredTags = new Map();
const declare = (text, limitName = '') => {
  const first = (declarations + moreDeclarations).split('\n').length;
  if (limitName !== '') {
    if (!(limitName in limits)) throw new Error(`unknown limit ${limitName}`);
    for (const i of text.split('\n').keys()) declaredTags.set(first + i, limitName);
  }
  moreDeclarations += `${text}\n`;
};

const cases = [];
let tag = '';
const add = (...codes) => {
  for (const code of codes.flat()) cases.push({ code, tag });
};
// expect adds a statement that must be static, or not, in eslint-utils: a check of what this
// file says about it.
const expect = (code, isStatic) => {
  cases.push({ code, tag, isStatic });
};
const limit = (name, fill) => {
  if (!(name in limits)) throw new Error(`unknown limit ${name}`);
  tag = name;
  fill();
  tag = '';
};
const split = text => text.split('\n');

// The statements of the first version of the test (computed by hand from ESLint then).
add(split(String.raw`1
-0
0x10
1_000
1e21
0.1 + 0.2
12345678901234567890n
'aA\n'
"😀".length
${'`t${one}${list}${record}${regexp}`'}
true
null
/a\/b/giu
/(/
/a/gg
one
text
list
record
regexp
sum
chain
neverWritten
reassigned
updated
nonNullUpdated
castAssigned
dup
uninitialized
destructured
pushed
sorted
member
optional
chained
self
cycleA
declared
Klass
ambient
shadow
undefined
NaN
Infinity
Math.PI
Number.MAX_SAFE_INTEGER
String.length
String.name
Date.length
Int8Array.BYTES_PER_ELEMENT
RegExp.lastMatch
globalThis
unknownName
typeof one
void one
!one
~one
-'3'
+'0x10'
+1n
-1n
1n + 1
2n ** 64n
7 % -2
(-7) % 2
2 ** 0.5
(-8) >>> 1
'b' > 'a'
null == undefined
null === undefined
[] + {}
[1, [2, 3]] + ''
one && text
0 || 'fallback'
null ?? 'default'
one ? 'yes' : 'no'
(one, text)
text as string
text satisfies string
<string>text
list!
list[0]
list['1']
list[2]
list.length
text[0]
text.length
record.k
record['n']
record.missing
record.toString
regexp.source
regexp.flags
regexp.global
regexp.lastIndex
regexp.unicodeSets
record?.k
null?.a.b
undefined?.()
[1, , 3]
[...list, ...'ab']
{ ...record, [text]: 1, 2: 'two', 1: 'one' }
{ m() {} }
{ get g() { return 1; } }
String(one)
String(Symbol.iterator)
Number('12px')
Number(5n)
parseInt('12px')
parseInt('0x1F')
parseInt('z', 36)
parseFloat('1.5e3x')
isNaN('x')
Boolean('')
RegExp('a', 'g')
new RegExp('a/b')
new RegExp(regexp)
RegExp(regexp)
new RegExp('(')
Array.isArray(list)
Array.of(1, 2)
Math.max(1, 3, 2)
Math.min()
Math.round(-0.5)
Math.round(2.5)
Math.sign(-3)
Math.trunc(-1.7)
Math.sqrt(4)
Object.freeze(list)
'abc'.at(-1)
'abc'.charAt(1)
'abc'.charCodeAt(0)
'😀'.codePointAt(0)
'a'.concat('b', 1)
'abc'.endsWith('c')
'abc'.includes('b', 2)
'abcb'.indexOf('b', 2)
'abcb'.lastIndexOf('b')
'7'.padStart(3, '0')
'7'.padEnd(3)
'abcdef'.slice(-3, -1)
'abcdef'.substring(4, 1)
'abcdef'.substr(-4, 2)
'abc'.startsWith('ab')
'  a  '.trim()
'  a  '.trimStart()
'  a  '.trimEnd()
[1, 2, 3].at(-1)
[1].concat([2, [3]], 4)
[NaN].includes(NaN)
[NaN].indexOf(NaN)
[1, 2, 1].lastIndexOf(1)
[1, null, , 2].join('-')
[1, 2, 3].slice(1)
[1, 2].toString()
${'String.raw`a\\n${one}`'}
Math.fround(0.1)
Math.clz32(1)
Math.imul(0x7fffffff, 3)
Math.sqrt(-1)`));

// Values of the kinds veslint models, as expressions.
const strings = [`''`, `'a'`, `'abc'`, `' aB1 '`, `'12'`, `'0x1F'`, `'-1.5e3'`, `'Σ'`, `'😀x'`];
const numbers = ['0', '-0', '1', '-1', '1.5', '255', 'NaN', 'Infinity', '-Infinity', '2 ** 31', '1e21', '0.1'];
const primitives = ['undefined', 'null', 'true', 'false', ...numbers, ...strings, '1n', '-5n', '0n', 'Symbol.iterator'];
const objects = [
  '[]',
  '[1, 2, 3]',
  `['b', , 'a']`,
  '[[1, [2, [3]]]]',
  `[null, undefined, NaN, 0, '0', false]`,
  '{}',
  `{ a: 1, b: 'x' }`,
  `{ length: 2, 0: 'p', 1: 'q' }`,
  '/a/g',
  `new Map([[1, 'one'], ['k', [2]]])`,
  `new Set([1, 'a', 1])`,
];
const iterators = ['new Map().keys()', `new Set([1]).values()`, '[1, 2].entries()'];
const builtins = ['String', 'Math', 'JSON', 'Map', 'Symbol'];
const values = [...primitives, ...objects, ...builtins];
// Values that fewer statements use.
const boxed = [`new String('str')`, 'new Number(7)', 'new Boolean(false)', 'Object(1n)', 'Object(Symbol.iterator)'];
const dateValues = ['new Date(86400000)', 'new Date(NaN)'];
const symbols = [`Symbol.for('k')`];
const prototypes = ['Array.prototype', 'Object.prototype', 'String.prototype', 'Number.prototype', 'Function.prototype', 'RegExp.prototype', `'x'.slice`];
const pairs = ['undefined', 'null', 'true', '0', '1', 'NaN', `''`, `'a'`, `'1'`, '1n', 'Symbol.iterator', '[2]', '{}', 'new Set([1])', 'String'];
const paren = code => (/^[A-Za-z_$][\w.$]*$|^\[.*\]$|^'[^']*'$/.test(code) ? code : `(${code})`);
const others = [...boxed, ...dateValues, ...symbols, ...prototypes];
// Strings with a surrogate without its pair: a V string cannot hold them, veslint's values can.
const loneSurrogates = [String.raw`'\ud800'`, String.raw`'a\udc00b'`];
// each adds a statement for each value and, if `all`, for each of the others.
const each = (make, all = false) => {
  add(values.map(make));
  if (!all) return;
  add(loneSurrogates.map(make));
  add(others.map(make));
};

// Operators.
for (const operator of ['typeof', 'void', '!', '-', '+', '~']) each(v => `${operator} ${paren(v)}`, ['typeof', '+'].includes(operator));
add('delete record.k', 'delete list[0]', 'delete (1, 2)');
const binary = ['==', '!=', '===', '!==', '<', '<=', '>', '>=', '<<', '>>', '>>>', '+', '-', '*', '/', '%', '**', '|', '^', '&'];
// Every pair of values for some operators, and a few pairs for the ones that work like them.
const allPairs = ['==', '===', '<', '>=', '<<', '>>>', '+', '-', '/', '%', '**', '&'];
const fewer = ['null', '1', `'a'`, '1n', '[2]', '{}'];
for (const operator of binary) {
  const operands = allPairs.includes(operator) ? pairs : fewer;
  const bitwise = ['<<', '>>', '|', '^', '&'].includes(operator);
  for (const a of operands) {
    for (const b of operands) add(`${paren(a)} ${operator} ${paren(b)}`);
  }
  if (['==', '<', '+', '-'].includes(operator)) {
    add(others.flatMap(v => [`${paren(v)} ${operator} 1`, `'1' ${operator} ${paren(v)}`, `${paren(v)} ${operator} ${paren(v)}`]));
  }
}
for (const operator of ['&&', '||', '??', 'in', 'instanceof']) {
  for (const a of pairs) for (const b of ['undefined', `'a'`, 'String', 'unknownName', '(1n + 1)']) add(`${paren(a)} ${operator} ${b}`);
}
const bigints = ['0n', '1n', '-1n', '5n', '-6n', '64n', '-64n', '12345678901234567890n', '-12345678901234567891n'];
for (const operator of ['+', '-', '*', '/', '%', '**', '<', '==']) {
  // A power of more than 32 bits is a RangeError, except of 0, 1 and -1.
  for (const a of bigints) for (const b of operator === '**' ? bigints.slice(0, 7) : bigints) add(`${paren(a)} ${operator} ${paren(b)}`);
}
add('5n ** 12345678901234567890n', '(-6n) ** 12345678901234567890n');
// The shift and bitwise operators work on infinite two's complement; `>>` rounds toward minus
// infinity; a shift by a negative amount goes the other way.
for (const operator of ['<<', '>>', '&', '|', '^']) {
  for (const a of bigints) for (const b of bigints.slice(0, 7)) add(`${paren(a)} ${operator} ${paren(b)}`);
}
add('0n ** 12345678901234567890n', '1n ** 12345678901234567890n', '(-1n) ** 12345678901234567891n', '(-1n) ** 12345678901234567890n', '(-1n) ** 0n');
add('-5n >> 1n', '-5n >> 100n', '5n >> 100n', '-1n >> 12345678901234567890n', '1n >> 12345678901234567890n', '-5n << -1n', '5n << 0n', '0n << 12345678901234567890n', '1n << 12345678901234567890n', '1n << 1000n', '(1n << 1000n) >> 999n');
add('-1n & 255n', '-256n | 15n', '-7n ^ -8n', '12345678901234567890n & -12345678901234567891n', '-12345678901234567891n | 12345678901234567890n', '(2n ** 64n) ^ -1n', '(2n ** 70n - 1n) & -(2n ** 65n)');
add('(2n ** 70000n) > 0n', '(1n << 70000n) > 0n', '(3n ** 50000n) % 7n', '(-1n << 65536n) < 0n');
add(bigints.map(v => `${paren(v)} >>> 1n`), bigints.map(v => `~${paren(v)}`), bigints.map(v => `-${paren(v)}`), '2n ** 4294967296n', '2n ** -1n', '1n / 0n', '1n % 0n');
each(v => `${paren(v)} ? 1 : 2`);
each(v => `\`<\${${v}}>\``, true);
each(v => `[...${paren(v)}]`, true);
each(v => `({ ...${paren(v)} })`);
add(values.map(v => `({ [${v}]: 1 })`));
add(loneSurrogates.map(v => `({ [${v}]: 1 })`), String.raw`({ '\ud800': 1, '\ud801': 2 })`, String.raw`({ '\ud800': 1, ['\ud800']: 2, '\ufffd': 3 })`, String.raw`({ ['\ud800']: 1 })['\ud800']`, String.raw`({ ['\ud800']: 1 })['\ufffd']`, String.raw`Object.keys({ ['\ud800a']: 1 })`, String.raw`Object.entries({ '\udc00': 1 })`, String.raw`({ ...{ '\ud800': 1 } })`, String.raw`({ ['\ud83d' + '\ude00']: 1 })`, String.raw`Object.keys({ '\ud83d\ude00': 1, '😀': 2 })`);
add(others.map(v => `({ [${v}]: 1 })`));
each(v => `String.raw\`a\${${v}}b\\n\``);

// Property reads.
const keys = [
  `'length'`, `'constructor'`, `'toString'`, `'valueOf'`, `'name'`, '0', `'1'`, '-1', '1.5', `'size'`, `'source'`, `'flags'`, `'global'`, `'lastIndex'`,
  `'unicodeSets'`, `'description'`, `'at'`, `'a'`, `'get'`, `'has'`, `'keys'`, `'values'`, `'entries'`, `'next'`, `'missing'`, '[0]', `['size']`, `['source']`, '{}', 'null', '1n',
];
const notBuiltin = v => !builtins.includes(v);
for (const key of keys) {
  add(values.filter(notBuiltin).map(v => `${paren(v)}[${key}]`));
  if ([`'length'`, `'constructor'`, `'toString'`, '0'].includes(key)) {
    add(loneSurrogates.map(v => `${v}[${key}]`));
  }
  add(others.map(v => `${paren(v)}[${key}]`));
  add(builtins.map(v => `${v}[${key}]`));
  add(iterators.map(v => `${paren(v)}[${key}]`));
}
add(iterators.flatMap(v => [`typeof ${paren(v)}`, `!${paren(v)}`, `+${paren(v)}`, `${paren(v)} + ''`, `[...${paren(v)}]`, `({ ...${paren(v)} })`, `${paren(v)}()`, `${paren(v)}?.()`, `String(${v})`, `Object.keys(${v})`, `Array.of(...${paren(v)})`, `new Set(${v})`, `Object(${v})`]));
add(iterators.flatMap(v => [`${paren(v)}?.x`, `${paren(v)}?.[0]`, `new Map([${v}])`]));
for (const key of ['Symbol.iterator', 'Symbol.toStringTag', 'Symbol.toPrimitive', 'Symbol.species']) add([...values, ...others, ...iterators].map(v => `${paren(v)}[${key}]`));
// `__proto__` of a primitive is its prototype object; of an object, a getter eslint-utils does not
// allow.
add(values.filter(v => primitives.includes(v)).map(v => `${paren(v)}.__proto__`));
add(values.filter(v => !primitives.includes(v)).map(v => `${paren(v)}.__proto__`));
add(values.map(v => `${paren(v)}.prototype`));
each(v => `${paren(v)}?.x`);
each(v => `${paren(v)}?.[0]`);
each(v => `${paren(v)}?.()`);
each(v => `${paren(v)}()`);

// Every own property of every builtin object that an expression names.
const expressible = name => !name.includes('%') && !name.startsWith('TypedArray');
{
  for (const object of builtinObjects) {
    const name = builtinName(object);
    if (!expressible(name)) continue;
    for (const key of Reflect.ownKeys(object)) {
      add(typeof key === 'symbol' ? `${name}[${symbolName(key)}]` : /^[A-Za-z_$][\w$]*$/.test(key) ? `${name}.${key}` : `${name}[${JSON.stringify(key)}]`);
    }
  }
  add(`'a'.slice.length`, `'a'.slice.name`, `'a'.slice.call`, `'a'.slice.prototype`, `[].concat.length`, `Int8Array.from`, `Int8Array.from.name`, `Function.prototype.name`, `typeof Function.prototype`, `String.toString`, `String.constructor`, `String.call`, `Math.max.name`, `map.get.name`, `set.has.length`);
}
add(`isPrototypeOf`, `record.isPrototypeOf`, `isPrototypeOf === record.isPrototypeOf`, `list.isPrototypeOf === 'a'.isPrototypeOf`, `map.isPrototypeOf === isPrototypeOf`, `record.hasOwnProperty === isPrototypeOf`);
add(`''.trimLeft === ''.trimStart`, `Number.parseInt === parseInt`, `new Set().keys === new Set().values`, `'a'.slice === 'b'.slice`, `[].concat === ''.concat`, `map.get === new Map().get`, `map.keys === set.keys`);

// Calls of every function eslint-utils calls, Math aside: its functions have statements of their
// own, and the js_math_test.v part of rules/rules_test.v checks the transcendental ones against V8 on millions of arguments.
const stringArgs = ['', '0', '1', '-1', 'NaN', `'a'`, `'b', 1`, '1, 2', '-2, 5', 'undefined, 1', 'Infinity', `'1'`, 'null', '{}', '[1]', '/a/', 'Symbol.iterator', '1n', `'B', -Infinity`, '2, 1', `'', 2`, 'new Set()'];
const stringReceivers = [`'abcabc'`, `' aB1 '`, `'😀b'`];
const arrayArgs = ['', '0', '1', '-1', 'NaN', `'a'`, `'b', 1`, '1, 2', '-2, 5', 'undefined, 1', 'Infinity', 'null', '[1]', '2, -1', 'NaN, 1', 'new Map()', 'Symbol.iterator', '1n, 1n'];
const callbackArgs = ['Boolean', 'String', 'Number', 'isNaN', 'Array.isArray', 'Number.isFinite', 'parseInt', 'Object', `''.includes, 'a1NaN'`, '1', ''];
const arrayReceivers = ['[]', `[1, 2, 'a', NaN, 1]`, `['b', , 'a', undefined, null]`, '[[1, [2, [3, [4]]]], 0]', `[0, '', 'x', [], {}]`];
const generalArgs = [...values, `'a', 'b'`, '1, 2', `'x', 16`, 'undefined, 2', '[1, 2], [1, 2]', 'NaN, NaN', '0, -0', `'%E4%F6%FC'`, `'a b&c=d/é😀;?:@#'`, `'2020-01-01T00:00:00Z'`];
// Fewer of them for Date, which reads its arguments its own way.
const fewArgs = ['undefined', 'null', 'true', '1', '-1.5', `''`, `'abc'`, `'a b&c=d/é😀;?:@#'`, `'%E4%F6%FC'`, `'2020-01-01T00:00:00Z'`, '1n', 'Symbol.iterator', '[1, 2, 3]', '{}', 'String', `'a', 'b'`, '65, 0x1f600'];
for (const name of callAllowedNames) {
  if (name.startsWith('Math.')) continue;
  {
    if (name.startsWith('String.prototype.')) {
      const method = name.slice('String.prototype.'.length);
      for (const receiver of stringReceivers) add(stringArgs.map(args => `${receiver}.${method}(${args})`));
    } else if (name.startsWith('Array.prototype.')) {
      const method = name.slice('Array.prototype.'.length);
      const callback = /^Array\.prototype\.(every|filter|find|findIndex|some)$/.test(name);
      for (const receiver of callback ? arrayReceivers.slice(1, 3) : arrayReceivers) add((callback ? callbackArgs : arrayArgs).map(a => `${receiver}.${method}(${a})`));
    } else if (/\.prototype\./.test(name)) {
      const [owner, method] = name.split('.prototype.');
      const receivers = owner === 'Map' ? ['map', 'new Map()', 'new Map(map)', 'set', 'record'] : owner === 'Set' ? ['set', 'new Set()', `new Set('aab')`, 'map', 'list'] : ['255', '0.5', '-1.5e-7', '1e21', 'NaN', '-0', '123.456', '1 / 3'];
      const args = owner === 'Number' ? ['', '0', '1', '2', '16', '36', '37', '1.9', '-1', '100', '101', 'NaN', 'Infinity', 'undefined', `'8'`, 'null', '1n'] : ['', '1', `'k'`, `'a'`, 'NaN', '0', '-0', '[2]', 'undefined'];
      for (const receiver of receivers) add(args.map(a => `${paren(receiver)}.${method}(${a})`));
    } else if (name === 'Object') {
      const boxes = args => !/^(undefined|null|\[|\{|\/|new )/.test(args) && !builtins.includes(args);
      add(generalArgs.filter(args => !boxes(args)).map(args => `Object(${args})`), 'Object()', 'Object`a${1}`');
      add(generalArgs.filter(boxes).map(args => `Object(${args})`));
    } else {
      const args = name === 'Date' ? fewArgs : generalArgs;
      limit_or_core(name === 'Date' ? 'clock' : '', () => add(args.map(a => `${name}(${a})`), `${name}()`, `${name}\`a\${1}\``));
    }
  }
  if (!/\.prototype\./.test(name)) {
    // `new` of a function that is not a constructor throws.
    limit_or_core(name === 'Date' ? 'clock' : '', () => add(`new ${name}()`, `new ${name}`));
    add(`new ${name}([[1, 2]])`, `new ${name}(null)`, `new ${name}(1)`, `new ${name}('a')`);
    // As a callback, with three arguments.
    add(`[0, 'a', null].filter(${name})`);
  }
}
function limit_or_core(name, fill) {
  if (name === '') fill();
  else limit(name, fill);
}
// Each of the other values as the argument of each function.
for (const f of ['String', 'Number', 'Boolean', 'Object', 'Object.keys', 'Array.isArray', 'isNaN', 'parseInt', 'RegExp', 'Array.of', 'Object.is']) add(others.map(v => `${f}(${v})`));
add(others.map(v => `'abc'.concat(${v})`), others.map(v => `[1].includes(${v})`), others.map(v => `new Set([${v}]).size`), others.map(v => `new Map([[${v}, 1]]).size`));
add('Object.freeze()', 'Object.freeze(1, 2)', 'Object.seal(list)', 'Object.preventExtensions(record)', 'Object.isFrozen(Object.freeze({}))', 'new Object.freeze(list)', 'Object.freeze?.(list)', `list.concat?.(3)`, `null?.concat(3)`, `list.missing?.(3)`, `list.missing(3)`, `(list.concat)(3)`, `(list?.concat)(3)`, `(list?.concat)?.(3)`, `(null?.concat)?.(3)`);
// What eslint-utils does not call either.
add(`Object.assign({}, record)`, `Object.fromEntries([['a', 1]])`, `Object.getOwnPropertyNames(record)`, `JSON.stringify(record)`, `'abc'.toLocaleUpperCase()`, `'ABC'.toLocaleLowerCase()`, `'abc'.localeCompare('b')`, `'abc'.repeat(2)`, `'abc'.split('')`, `'abc'.replace('a', 'b')`, `'abc'.match(/a/)`, `['a', 'b'].map(String)`, `[1, 2].reverse()`, `[1, 2].reduce(Math.max)`, `[3, 1].sort()`, `[1, 2].forEach(String)`, `[1, [2]].flatMap(String)`, `[1, 2].findLast(Boolean)`, `[1, 2].toReversed()`, `Number.isInteger(1)`, `Number.isSafeInteger(1)`, `Symbol()`, `Symbol('a')`, `Date.now()`, `Date.UTC(2020)`, `({}).toString()`, `({}).hasOwnProperty('a')`, `true.toString()`, `1n.toString()`, `/a/.toString()`, `/a/.test('a')`, `/a/.exec('a')`, `Array(3)`, `new Array(3)`, `Array.from('ab')`, `new Function('return 1')`, `(() => 1)()`, `(function () {})`, `class {}`, `new Klass()`, `declared()`, `this`, `import.meta`, `one++`, `one += 1`, `one = 5`, `[one, text] = [1, 'a']`, `one!`, `<any>one`, `one as const`, `(one)`, `text satisfies unknown`, `list<number>`, `map.set(1, 2)`, `map.delete(1)`, `map.forEach(String)`, `set.add(1)`, `set.union(set)`, `set.isSubsetOf(set)`, `Map.groupBy([1], String)`, `new WeakMap()`, `new WeakSet()`, `new Promise(String)`, `new Int8Array(2)`, `new ArrayBuffer(2)`, `new Proxy({}, {})`, `Reflect.ownKeys(record)`, `new Symbol()`, `new BigInt(1)`, `new parseInt('1')`, `new isNaN(1)`, `new Array.isArray([])`, `new ''.slice(1)`, `new (new Map().get)(1)`);

// Map and Set, the iterators and Object.*.
add(split(String.raw`map
set
map.size
set.size
map['size']
set['size']
map[['size']]
map.size()
Map.prototype.size
Set.prototype.size
map.get(1)
map.get('k')
map.get(NaN)
map.get('missing')
map.get()
map.has(-0)
map.has(NaN)
set.has(0)
set.has(-0)
set.has('a')
set.has()
map.get
map.constructor
set.constructor === Set
map.toString
map.hasOwnProperty
map.missing
map.set
map.getOrInsert
set.union
set.keys
[...map]
[...map.keys()]
[...map.values()]
[...map.entries()]
[...set]
[...set.keys()]
[...set.values()]
[...set.entries()]
[...map][0] === [...map][0]
[...map][1][1] === map.get('k')
new Map(map).get('k') === map.get('k')
new Map(map).get('k')
new Map([[1, 2], [1, 3]])
new Map([[1, 2], [1, 3]]).size
new Map([[-0, 'z']])
new Map([[-0, 'z']]).keys()
new Map([[0, 'a'], [-0, 'b']])
new Map([[NaN, 'a'], [NaN, 'b']])
new Map([[[], 'a'], [[], 'b']]).size
new Map([[list, 'a'], [list, 'b']]).size
new Map([['1', 'a'], [1, 'b'], [1n, 'c'], [true, 'd'], [null, 'e'], [undefined, 'f']]).size
new Map([1])
new Map(['ab'])
new Map([[1]])
new Map([[]])
new Map([[, 1]])
new Map([[1, , 3]])
new Map([{ 0: 'k', 1: 'v' }])
new Map([{}])
new Map([/a/])
new Map([map])
new Map([String])
new Map([[1, 2], 3])
new Map([null])
new Map(5)
new Map('ab')
new Map({})
new Map(null)
new Map(undefined)
new Map(undefined, 1)
new Map()
new Map
new Map(Object.entries({ a: 1, b: 2 }))
new Map(Object.entries({ a: 1, b: 2 })).get('b')
new Map(new Map([[1, 2]]).entries())
new Map([[1, 2]].values())
new Map([[1, 2]].entries())
new Map(set.entries())
new Map(map.keys())
new Map(...[[[1, 2]]])
new Map([...map, ['x', 'y']]).size
new Map([[1, 2]], ...list)
new Map(unknownName)
new Map([[unknownName, 1]])
new Map(1n + 1)
Map()
Set()
Map([])
Set([])
new Set('hello')
new Set('😀a')
new Set([NaN, NaN, 0, -0, '0', [], []])
new Set([NaN, NaN, 0, -0, '0', [], []]).size
new Set([, 1, undefined])
new Set(5)
new Set({})
new Set(null)
new Set()
new Set
new Set(new Set([1, 2]).values())
new Set(set)
new Set(map)
new Set(map.keys())
new Set(map.values())
new Set([[1, 2]].entries())
new Set([1, 2].keys())
new Set([...set, 2])
new Set(list).has(2)
new Set([1, 2]).size + new Map([[1, 2]]).size
new Set([list]).has(list)
new Set([[1]]).has([1])
typeof map
typeof set
typeof map.keys()
typeof set.values()
typeof map.get
!map
map ? 1 : 2
map + ''
map + 1
+map
-set
String(set)
String(map)
${'`${map}${set}`'}
String(map.keys())
String(map.entries())
String(set.values())
String(set.entries())
String([].keys())
[1].entries() + ''
[map, set] + ''
[map.keys()].join()
map == map
map === map
new Map() == new Map()
set == '[object Set]'
set === set
map.keys() == map.keys()
Object.keys(map)
Object.values(map)
Object.entries(set)
Object.keys(map.keys())
({ ...map })
({ ...set, a: 1 })
({ ...[].keys() })
[map].includes(map)
[set].indexOf(set)
Array.isArray(map)
Array.of(...set)
Array.of(...map.keys())
Array.of(...[1, 2].values())
String.fromCharCode(...new Set([65, 66, 65]))
[...[1, 2].entries()]
[...[1, , 3].keys()]
[...[1, , 3].values()]
[...[].values()]
[...[1, 2].values(), ...new Set([3])]
[...list.entries()][1][1]
[1, 2].keys()
[1, 2].values()
[1, , 3].entries()
[1, 2].keys(1)
'abc'.keys
[...map.keys()].includes('k')
[...map.values()].indexOf('one')
[...set].join('-')
[...set].length
[...new Set('aabbc')].join('')
[...new Map([['a', 1]])][0]
[...new Map([['a', 1]])][0][0]
written
written.get('a')
written.size
added
added.has(1)
cleared.size
assigned
map.keys === new Map().keys
map.entries()
set.entries()
null?.size
map?.size
map?.get(1)
map.get?.(1)
map.missing?.(1)
(map.get)(1)
(map?.get)(1)
new Map([[1, 2]])?.get(1)`));
add('set.values().constructor', '[].keys().missing', '[].keys().length', 'new Map([[1].keys()])', 'new Map([map.keys()]).size');
// What iterators have: next, the helpers of %IteratorPrototype% and Object.prototype.
add('[].keys().next === [1].values().next', 'map.keys().next === set.values().next', '[].keys().map === map.keys().map', '[].keys().take', 'set.values().toArray', '[].keys().hasOwnProperty', '[].keys().next()', '`${[].keys()}`');
add(split(String.raw`Object.keys(list)
Object.keys(['x', 'y'])
Object.values(['x', 'y'])
Object.entries(['x', 'y'])
Object.keys([1, , 3])
Object.values([1, , 3])
Object.entries([1, , 3])
Object.keys('ab')
Object.values('ab')
Object.entries('ab')
Object.keys('😀')
Object.keys('')
Object.keys(1)
Object.values(true)
Object.entries(1n)
Object.keys(Symbol.iterator)
Object.keys(regexp)
Object.values(regexp)
Object.keys(String)
Object.keys(Math)
Object.entries(JSON)
Object.keys(Array.isArray)
Object.keys(null)
Object.keys(undefined)
Object.keys()
Object.values()
Object.entries(null)
Object.keys(unknownName)
Object.keys(record)
Object.values(record)
Object.entries(record)
Object.entries({ b: 1, a: 2, 1: 3, 0: 4 })
Object.keys({})
Object.keys(list, record)
Object.keys(Object.keys(record))
Object.entries(Object.entries(record))
Object.keys(list) === Object.keys(list)
Object.entries(list)[0] === Object.entries(list)[0]
Object.keys(list).length
Object.keys(list).includes('1')
Object.values('ab').join('')
Object.entries(list)[1][0]
Object()
Object(null)
Object(undefined)
Object(list)
Object(list) === list
Object(record).k
Object(regexp)
Object(map).size
Object(String)
Object(Math)
Object({}, 1)
new Object()
new Object(null)
new Object(list)
new Object(record).k
typeof Object()
Object.keys(Object())
Object.is(NaN, 0 / 0)
Object.is(0, -0)
Object.is(-0, -0)
Object.is(list, list)
Object.is('a', 'a')
Object.is(1n, 1n)
Object.is(map, map)
Object.is(new Map(), new Map())
Object.is()
Object.is(undefined)
Object.is(null, undefined)
Object.is(Symbol.iterator, Symbol.iterator)
Object.is(String, String)
Object.isFrozen(1)
Object.isFrozen('a')
Object.isFrozen(null)
Object.isFrozen()
Object.isFrozen(list)
Object.isFrozen([])
Object.isFrozen({})
Object.isFrozen(regexp)
Object.isFrozen(map)
Object.isFrozen(String)
Object.isFrozen(Math)
Object.isFrozen(Symbol.iterator)
Object.isFrozen(Object.freeze(list))
Object.isSealed(null)
Object.isSealed(1n)
Object.isSealed(record)
Object.isSealed(set)
Object.isSealed(Object.seal(record))
Object.isSealed(JSON)
Object.isExtensible(1)
Object.isExtensible()
Object.isExtensible(regexp)
Object.isExtensible(Math)
Object.isExtensible(list)
Object.isExtensible(map.keys())
Object.isExtensible(Object.preventExtensions(record))
Object.isExtensible(String)`));
add(`Object(1)`, `Object('a')`, `Object(true)`, `new Object('a')`, `new Object(1)`, `Object('ab').length`, `Object.keys(Object('ab'))`, `typeof Object(1)`, `Object(1) + 1`, `new String('ab')[0]`, `new Number(5).toFixed(1)`, `new Boolean(false) ? 1 : 2`, `[...new String('ab')]`, `new String('a') == 'a'`);
// The objects of primitives: own indexes and length for a String object, the methods of the
// prototype of the primitive (thisNumberValue takes a Number object), valueOf before toString but
// for the hint `string`, a symbol's object converted to its symbol, and identity.
add(`new String('a') === new String('a')`, `Object(1) === Object(1)`, `new Number(1) == new Number(1)`, `new String('ab').slice(1)`, `new String('ab').toString()`, `new Number(255).toString(16)`, `new Boolean(true).toString()`, `\`\${new Number(2)}\``, `String(new Number(2))`, `new Number(2) + ''`, `String(new Boolean(false))`, `new Boolean(false) + 1`, `Object(1n) + 1n`, `String(Object(1n))`, `Object(Symbol.iterator) == Symbol.iterator`, `Object(Symbol.iterator).description`, `Object(Symbol.iterator).toString`, `String(Object(Symbol.iterator))`, `[...Object(1)]`, `({ ...new String('ab') })`, `Object.entries(new String('ab'))`, `new String(Symbol.iterator)`, `new Number(1n)`, `new Number('0x10')`, `new Boolean()`, `new String()`, `new String('ab').length`, `new String('ab')[2]`, `new String('ab').constructor`, `Object(1).constructor`, `new String('a') < new String('b')`, `Object.keys(new Number(1))`, `new Set([new String('a'), new String('a')]).size`, `new Map([[Object(1), 2]]).get(Object(1))`, `[Object(1)].includes(Object(1))`, `Object(Object(1)) === Object(1)`, `Array.isArray(new String('a'))`, `({ [new String('k')]: 1 })`, `record[new String('k')]`);

// The other limits.
add(`Symbol.for('a') === Symbol.for('a')`, `Symbol.for('a').description`, `String(Symbol.for('a'))`, `typeof Symbol.for('a')`, `Symbol.keyFor(Symbol.iterator)`, `Symbol.keyFor(Symbol.for('a'))`);
// The registry: one symbol per key (the key is ToString of the argument), never a well-known one.
add(`Symbol.for('a') === Symbol.for('b')`, `Symbol.for('Symbol.iterator') === Symbol.iterator`, `Symbol.for('Symbol.iterator').description === Symbol.iterator.description`, `Symbol.for() === Symbol.for('undefined')`, `Symbol.for(1) === Symbol.for('1')`, `Symbol.for({})`, `Symbol.for([1, 2]).description`, `Symbol.for(Symbol.iterator)`, `Symbol.for(1n).description`, String.raw`Symbol.for('\ud800').description`, String.raw`Symbol.keyFor(Symbol.for('\ud800'))`, `Symbol.keyFor('a')`, `Symbol.keyFor()`, `Symbol.keyFor(Symbol.for(''))`);
add(`[Symbol.for('a')].includes(Symbol.for('a'))`, `[Symbol.for('a')].indexOf(Symbol.for('a'))`, `new Map([[Symbol.for('a'), 1]]).get(Symbol.for('a'))`, `new Set([Symbol.for('a'), Symbol.for('a'), Symbol.iterator]).size`, `Object.is(Symbol.for('a'), Symbol.for('a'))`, `Symbol.for('a') == Symbol.for('a')`, `Symbol.for('a') != Symbol.iterator`, `Symbol.for('a').toString()`, `Symbol.for('a').constructor`, `!Symbol.for('a')`, `[Symbol.for('a'), Symbol.iterator]`, `Symbol.for('x').description.length`);
add(`Symbol.iterator.description`, `Symbol.iterator.toString`, `Symbol.iterator.constructor`, `Symbol.iterator === Symbol.iterator`, `Symbol.iterator === Symbol.asyncIterator`, `Symbol.dispose.description`, `typeof Symbol.iterator`, `Symbol.iterator + ''`, `[Symbol.iterator] + ''`, `Symbol.for(Symbol.iterator)`, `Symbol.keyFor('a')`);
add(
    `({ [Symbol.iterator]: 1 })`, `({ [Symbol.iterator]: 1, a: 2 }).a`, `({ [Symbol.iterator]: 1 })[Symbol.iterator]`, `list[Symbol.iterator]`, `list[Symbol.iterator] === list.values`, `[][Symbol.unscopables].flat`, `text[Symbol.iterator].name`,
    `Math[Symbol.toStringTag]`, `map[Symbol.toStringTag]`, `map[Symbol.iterator] === map.entries`, `map[Symbol.iterator]()`, `set[Symbol.iterator]()`, `list[Symbol.iterator]()`, `regexp[Symbol.match].name`, `RegExp[Symbol.species]`, `RegExp[Symbol.species]('a')`,
    `[...{ length: 2, 0: 'a', [Symbol.iterator]: [].values }]`, `({ [Symbol.toStringTag]: 'Tag' }) + ''`, `({ [Symbol.toPrimitive]: Boolean }) + 1`, `[].concat({ [Symbol.isConcatSpreadable]: true, length: 1, 0: 'a' })`, `'abc'.startsWith({ [Symbol.match]: false })`, `Symbol.iterator[Symbol.toPrimitive]`,
);
add(
  `({ __proto__: null })`, `({ __proto__: null }).toString`, `({ __proto__: [1, 2] }).length`, `({ __proto__: { a: 1 }, b: 2 }).a`, `({ __proto__: 5 })`, `({ __proto__: record }).k`, `({ '__proto__': record }).k`, `({ ['__proto__']: null })`, `({ ['__proto__']: 1 })`, `({ ['__proto__']: record }).k`,
  `({ a: 1, ['__proto__']: 1 }).a`, `({ __proto__ })`, `({ __proto__, a: 1 }).a`, `({ ...{ ['__proto__']: record } }).k`, `[].__proto__`, `({}).__proto__`, `record.__proto__`, `String.__proto__`, `map.__proto__`,
  `({ __proto__: map }).size`, `({ __proto__: regexp }).source`, `Object.keys({ __proto__: { a: 1 }, b: 2 })`, `({ __proto__: null }) + ''`, `({ __proto__: null, __proto__: 1 })`,
);
add(`'a'.__proto__`, `'a'.__proto__ === String.prototype`, `(1).__proto__`, `'a'['__proto__']`);
// The prototype of an object literal: what it inherits, what Object.prototype.toString and the
// array methods read through it, and a `__proto__` that is an own property once the object no
// longer inherits the setter.
add(`({ __proto__: [1, 2] }).join()`, `[...{ __proto__: [1, , 3] }]`, `({ __proto__: [1, 2], f: [].join }).f('-')`, `({ __proto__: { __proto__: null } }).toString`, `({ __proto__: { __proto__: record } }).k`, `({ __proto__: map }) + ''`, `({ __proto__: Math }) + ''`, `({ __proto__: regexp }).lastIndex`, `({ __proto__: regexp }).test`, `({ __proto__: String }).fromCharCode(65)`, `({ __proto__: Math }).PI`, `({ __proto__: [1, 2] }).constructor`, `({ __proto__: null }).__proto__`, `({ __proto__: null, __proto__: record }).__proto__ === record`, `({ ...{ __proto__: null, __proto__: record } }).k`, `({ __proto__: new String('ab') }).length`, `({ __proto__: [].keys() }).next`, `Object.is({ __proto__: record }, { __proto__: record })`, `({ __proto__: { valueOf: Boolean } }) + 1`);
add(`null.__proto__`, `undefined?.__proto__`, `unknownName.__proto__`);
add(`[, 1].every(Boolean)`, `[0, 1].find(Boolean)`, `[3, 4].findIndex(Number.isFinite)`, `['1', '2', '3'].find(parseInt)`, `[[1], 2].filter(Array.isArray)`, `[1].some([].includes, [1])`, `[1].some(Symbol)`, `[1].every(Number.isInteger)`, `[...set].filter(Boolean)`, `[...map.values()].some(Array.isArray)`);
// Callbacks: `this` is the second argument; find and findIndex visit the holes; the truth of what
// the callback returns, also of the ones whose value veslint does not model.
add(`[, 0, , 1].find(Boolean)`, `[, 0].findIndex(isNaN)`, `[, ''].some(isNaN)`, `['a', 'b'].filter(''.includes, 'xa')`, `[1, 2].every(set.has, set)`, `[1, 'k'].filter(map.has, map)`, `[0, 1].filter(Object)`, `[0, ''].every(Date)`, `[0, ''].some(Array)`, `[Symbol.iterator].some(Symbol)`, `[2 ** 53].every(Number.isSafeInteger)`, `[0.5].some(Number.isInteger)`, `[1].filter(Object.freeze)`, `[[1], {}].filter(Object.keys)`, `[null].some(Object.keys)`, `[1].some(isPrototypeOf)`, `[[]].some(isPrototypeOf)`);
add(`[1].some(Array.prototype.includes, [1])`);
add(`[1].some(JSON.stringify)`, `[[1]].every(Array.from)`, `[{}].find(Object.getPrototypeOf)`, `[[1]].some(Reflect.ownKeys)`, `({ toString: JSON.stringify }) + ''`, `({ f: [].toString, join: JSON.stringify }).f()`, `({ toString: [].toString, join: [].join, length: 1, 0: 'x' }) + ''`, `({ valueOf: ''.at }) + 1`);
add(`[1, 2].every(1)`, `[].every(1)`, `[].some()`, `[1].filter(unknownName)`, `[1].find(() => true)`, `[1].some(declared)`, `[1].every(Map)`);
add(`[1, [2, [3, [4]]]].flat(-1)`, `[1, [2, , [3]]].flat('2')`, `[[1, [2]], 'ab'].flat(Infinity)`, `[...map].flat()`);
add(['', '2', 'NaN', '-Infinity', '1.9', 'null', `'x'`, '[1]', 'Symbol.iterator', '1n'].map(depth => `[1, [2, [3, [4]]]].flat(${depth})`));
add(`[[], [[]], , [, 1]].flat(Infinity)`, `[new Set([1]), [map], 'ab'].flat()`, `list.flat() === list`, `[[1], [2]].flat().length`, `[].flat()`);
const texts = [`'Å'`, `'ﬁ'`, `'é'`, `'한글'`, `'ẛ̣'`, `'a'`, String.raw`'\ud800'`];
for (const form of ['', `'NFC'`, `'NFD'`, `'NFKC'`, `'NFKD'`, 'undefined']) add(texts.map(t => `${t}.normalize(${form})`));
add(`'x'.normalize('NFD')`, `'é'.normalize('NFD').length`, `'ﬁ'.normalize('NFKC') === 'fi'`);
add(`'a'.normalize('x')`, `'a'.normalize(null)`, `'a'.normalize(Symbol.iterator)`, `'é'.normalize('nfc')`);
add(`(5).toString()`, `(255).toString(16)`, `(0.5).toString(2)`, `(-255).toString(36)`, `(1e21).toString(36)`, `(2 ** 53 + 2).toString(3)`, `(0.1).toString(3)`, `NaN.toString(2)`, `(1.5).toString(undefined)`, `(1 / 3).toString(10)`, `Number.MAX_VALUE.toString(2).length`);
add(`(1).toString(1)`, `(1).toString(37)`, `(1).toString(1n)`, `(1).toFixed(101)`, `(1).toPrecision(0)`, `(1).toExponential(-1)`);
// V8's DoubleToRadixCString: fraction digits up to the precision of the double, rounded to even
// with a carry, and zeros for the integer digits beyond it.
const radixValues = ['0.1', '0.7', '1 / 3', '2 / 3', '1 / 7', 'Math.PI', '-Math.E', '1e-10', '123456789.123', '0.9999999999999999', '99.99999999999999', '1 - 2 ** -53', '2 ** 60 + 2 ** 8', '1e300', '-1e-300', '5e-324', '2 ** -1022', '4.35', '255.5', '35', '36', '-0'];
for (const radix of ['2', '3', '7', '8', '16', '36']) add(radixValues.map(v => `(${v}).toString(${radix})`));
add(`(10).toString(10.5)`, `(1).toString(2.9)`, `(31).toString('16')`, `(31).toString([16])`, `(1).toString(-0)`, `(1).toString(NaN)`, `(1).toString(null)`, `(1).toString(Infinity)`, `Infinity.toString(16)`, `(-Infinity).toString(2)`, `(5e-324).toString(2).length`, `Number.MAX_VALUE.toString(36)`, `(1).toString(Symbol.iterator)`);
add(`encodeURIComponent('a b')`, `encodeURI('é/😀')`, `decodeURIComponent('%C3%A9')`, `decodeURI('%2F%20')`, `escape('é ü')`, `unescape('%u00e9%20')`, `encodeURIComponent()`, `decodeURI(list)`);
add(`decodeURI('%')`, String.raw`encodeURI('\ud800')`, `decodeURIComponent('%C0%80')`, `encodeURIComponent(Symbol.iterator)`);
// Encode and Decode: surrogates, the reserved set, each UTF-8 length and the URIErrors.
add(String.raw`encodeURIComponent('😀')`, String.raw`encodeURIComponent('\ud83d')`, String.raw`encodeURIComponent('\ude00x')`, String.raw`encodeURIComponent('\ud83dx')`, `encodeURI(";/?:@&=+$,#-_.!~*'()")`, `encodeURIComponent(";/?:@&=+$,#-_.!~*'()")`, String.raw`encodeURI('\x00\x7f\x80߿ࠀ￿')`, `encodeURI(1n)`, `encodeURI([1, 'a b'])`, `encodeURI({})`, `encodeURIComponent(String)`);
add(['%F0%9F%98%80', '%f0%9f%98%80', '%E2%82%AC', '%E2%82', '%E2%82%2', '%E2%82%AC%', '%ED%A0%80', '%F4%90%80%80', '%F4%8F%BF%BF', '%E0%80%80', '%E0%A0%80', '%80', '%FF', '%F8%80%80%80%80', '%C3%28', '%C3%', 'a%2', '%zz', '%23%3B%2f%41', '%25', '%E2%2582%AC'].flatMap(s => [`decodeURIComponent('${s}')`, `decodeURI('${s}')`]));
// Annex B: `%uXXXX` is only tried after `%u`, and a `%` that does not start an escape stays.
add([String.raw`\x00\x7f\xffĀ￿+-./@*_~`, '%u', '%u12', '%u1234', '%u12345', '%U1234', '%4', '%41%', '%u0025%41', '%%41', '%uD83D%uDE00', '%uzz00', '%u00zz'].map(s => `${s.startsWith('%') ? 'unescape' : 'escape'}('${s}')`));
add(`escape(String)`, `escape(unescape('%u0100%FF'))`, `unescape(escape('😀 a'))`);
add(`String.fromCodePoint(65, 0x1f600)`, `String.fromCodePoint()`, `String.fromCodePoint('65', [66], true, null)`);
add(`String.fromCodePoint(0x110000)`, `String.fromCodePoint(-1)`, `String.fromCodePoint(1.5)`, `String.fromCodePoint(1n)`, `String.fromCharCode(0x1f600, -1, 65.9, '66')`);
add(`String.fromCodePoint(0x10ffff)`, `String.fromCodePoint(0xd800, 0xdc00)`, `String.fromCodePoint(-0)`, `String.fromCodePoint(NaN)`, `String.fromCodePoint(Infinity)`, `String.fromCodePoint('0x41')`, `String.fromCodePoint([])`, `String.fromCodePoint({})`, `String.fromCodePoint(65, Symbol.iterator)`);
add('String.raw({ raw: ["a", "b", "c"] }, 1, 2, 3)', `String.raw({ raw: 'abc' }, 0, 1)`, 'String.raw({ raw: [] }, 1)');
add('String.raw({}, 1)', 'String.raw()', 'String.raw`\\u{zz}${1}\\n`', 'String.raw`a${Symbol.iterator}`', 'String.raw`a${map}${[...set]}`');
add(`String.raw({ raw: { length: 3, 0: 'x', 2: 'z' } }, 1, 2)`, `String.raw({ raw: ['a', 'b'] })`, `String.raw({ raw: ['a'] }, Symbol.iterator)`, `String.raw({ raw: ['a', 'b'] }, Symbol.iterator)`, `String.raw({ raw: { length: -1 } })`, `String.raw({ raw: { length: 2.9, 0: 1, 1: 2 } }, 0)`, `String.raw({ raw: 12 })`, `String.raw({ raw: null })`, `String.raw({ raw: 'ab' }, [1, 2], {})`, `String.raw('abc')`, `String.raw({ raw: ['a', 'b'] }, map)`, `String.raw({ raw: [[1], , 'c'] }, 2, 3)`, `String.raw({ raw: String })`);
add(`String.raw({ raw: { length: 1100000 } }).length`);
add(`isPrototypeOf(1)`, `list.isPrototypeOf(list)`, `'a'.isPrototypeOf('a')`, `map.isPrototypeOf(map)`);
add(`Object.prototype.isPrototypeOf(list)`, `Array.prototype.isPrototypeOf(list)`);
add(`isPrototypeOf(list)`, `isPrototypeOf({})`, `null.isPrototypeOf(1)`);
add(`record.isPrototypeOf({})`, `(1).isPrototypeOf([])`, `isPrototypeOf(null)`, `isPrototypeOf(Symbol.iterator)`, `String.isPrototypeOf(String)`, `Math.isPrototypeOf(Math)`, `set.isPrototypeOf(new Set().values())`);
// Math.f16round: ties to even, the subnormals, the largest finite value and no double rounding
// through binary32.
add(['', '0', '-0', 'NaN', 'Infinity', '-Infinity', '1', '-1', '1.337', '0.1', '65504', '65519.99', '65520', '-65520', '1e10', '2 ** -24', '2 ** -25', '2 ** -25 + 2 ** -60', '3 * 2 ** -25', '2 ** -14', '2 ** -14 - 2 ** -25', '1 + 2 ** -11', '1 + 3 * 2 ** -11', '1 + 2 ** -11 + 2 ** -40', '5e-324', `'2.5'`, `'x'`, 'null', '[]', '1n', 'Symbol.iterator', '2049', '2051', '4095'].map(v => `Math.f16round(${v})`));
// The transcendental functions of Math (rules/js_math.v): ToNumber of the argument, then V8's own
// function; atan2 and hypot with their arities.
const transcendental = ['acos', 'acosh', 'asin', 'asinh', 'atan', 'atanh', 'cbrt', 'cos', 'cosh', 'exp', 'expm1', 'log', 'log1p', 'log2', 'log10', 'sin', 'sinh', 'tan', 'tanh'];
add(['', '0', '-0', '1', '-1', '0.5', '2', '10', 'NaN', 'Infinity', '-Infinity', '1e300', `'3'`, '[2]', 'null', 'true', '1n', 'Symbol.iterator'].flatMap(v => transcendental.map(name => `Math.${name}(${v})`)));
add(`Math.atan2(1, 1)`, `Math.atan2(-0, -1)`, `Math.atan2()`, `Math.atan2(1)`, `Math.atan2(1n, 1)`, `Math.atan2(1, Symbol.iterator)`, `Math.atan2(Infinity, -Infinity)`);
add(`Math.hypot()`, `Math.hypot(3, 4)`, `Math.hypot(-0)`, `Math.hypot(1, 2, 3)`, `Math.hypot(1, 2, 3, 4, 5)`, `Math.hypot(NaN, Infinity)`, `Math.hypot('3', [4])`, `Math.hypot(1, 1n)`, `Math.hypot(Symbol.iterator, NaN)`, `Math.hypot(1e308, 1e308)`);
add(`Math.sin(Math.PI)`, `Math.cos(Math.PI) === -1`, `Math.exp(1) === Math.E`, `Math.log(Math.E)`, `Math.tan(Math.PI / 4)`, `Math.cbrt(-27)`, `Math.log10(1000)`, `Math.log2(8)`);
add(`({ f: ''.trim }).f()`, `({ f: ''.charAt }).f(1)`, `[''.at][0](0)`, `({ f: [].join, length: 2, 0: 'x', 1: 'y' }).f('-')`, `[[].join][0]()`, `({ f: [].includes, length: 1, 0: 1 }).f(1)`, `({ f: (5).toFixed }).f`, `({ f: Array.isArray }).f([])`, `({ f: String }).f(1)`, `[parseInt][0]('12')`, `({ get: map.get }).get`);
// The String methods take any receiver but undefined and null, through ToString, except toString;
// the Array methods take an object with a length (holes where an index is missing): concat does
// not spread it, and toString calls its join or gives Object.prototype.toString.
add(`({ f: ''.padEnd }).f(18, '-')`, `({ f: ''.at }).f(-1)`, `({ f: ''.toString }).f()`, `[''.slice][0]()`, `({ f: ''.includes }).f('ject')`, `({ f: ''.normalize, toString: 1 }).f()`);
add(`({ f: [].at, length: 3, 1: 'b' }).f(-2)`, `({ f: [].concat }).f(1, [2])`, `({ f: [].toString }).f()`, `({ f: [].toString, join: [].join, length: 1, 0: 'z' }).f()`, `({ f: [].toString, join: 1 }).f()`, `({ f: [].keys, length: 2 }).f()`, `({ f: [].every, length: 2, 0: 1, 1: 0 }).f(Boolean)`, `({ f: [].slice, length: 3, 0: 'a', 2: 'c' }).f()`, `({ f: [].join, length: -1 }).f()`, `({ f: [].join, length: '2', 0: 1 }).f()`, `({ f: [].indexOf, length: 2, 1: NaN }).f(NaN)`, `({ f: [].flat, length: 2, 0: [1, [2]], 1: 3 }).f(Infinity)`, `({ f: [].find, length: 2 }).f(isNaN)`);
add(`({ f: (5).toFixed }).f(1)`, `({ get: map.get }).get(1)`, `({ has: set.has }).has(1)`, `[map.get][0](1)`, `({ keys: map.keys }).keys()`);
add(`({ valueOf: Boolean }) + 1`, `String({ valueOf: Boolean, toString: Number })`, `+{ valueOf: Boolean }`, `({ toString: String }) + ''`, `[{ toString: Boolean }] + ''`, `({ toString: 1 }) + ''`, `({ valueOf: 1 }) + 1`, `({ toString: Number }) == 0`);
// OrdinaryToPrimitive: valueOf first, toString first for a string; eslint-utils joins a template
// literal with `+`, so its parts are converted as `+` converts them.
add('`${{ valueOf: Boolean, toString: Number }}`', `[{ valueOf: Boolean }] + ''`, `({ valueOf: String }) < 'a'`, `({ toString: [].join }) + ''`, `({ toString: Boolean, valueOf: 1 }) == false`, `String({ toString: Object })`, `({ valueOf: Array.of }) + 1`, `({ toString: ''.trim }) + ''`, `({ toString: ''.trim }).toString()`, `({ f: [].toString, join: [].toString }).f()`, `({ f: [].toString, join: ''.trim }).f()`, `({ [{ toString: Number }]: 1 })`, `record[{ toString: () => 'k' }]`, `({ valueOf: Symbol.for }) + ''`, `-{ valueOf: Number.isNaN }`);
add(`({ valueOf: 1, toString: 2 }) + ''`, `({ toString: Object }) + ''`, `({ valueOf: 1 })`, `({ valueOf: 1 }).valueOf`, `typeof { toString: 1 }`, `!{ valueOf: Boolean }`);
add(String.raw`'\ud800'.length`, String.raw`'\ud800' + 'a'`, String.raw`'😀b\ud800'.at(-1)`, String.raw`'\ud83d' + '\ude00'`, String.raw`['\udc00'].join()`, String.raw`'a\ud800'.endsWith('\ud800')`);
add(String.raw`'\ud83d\ude00'.length`, String.raw`'\u{1f600}'.codePointAt(0)`, String.raw`'\ud83d\ude00' === '😀'`);
add(`'ab'.padEnd(1100000).length`, `'ab'.padStart(2 ** 21, 'xy').length`, `({ f: [].includes, length: 2 ** 21 }).f(1)`);
add(`'a'.padEnd(Infinity)`, `'a'.padEnd(2 ** 31)`, `''.padEnd(2 ** 20).length`, `'a'.padEnd(2 ** 31, '')`);
add(`deep${chainLength}`, `deep105`, `[deep102]`);
add('deep90', 'deep95', `[deep90, deep90].length`);
limit('clock', () => add('new Date()', 'Date()', 'new Date() - 0', 'Date(5)', '`${new Date()}`', '({ [Symbol.toPrimitive]: Date.now }) - 0', 'Date.parse({ toString: Date })'));
add(
    split(String.raw`new Date(0)
new Date(0) < new Date(1)
+new Date(5)
new Date(5) - 1
Number(new Date(5))
typeof new Date()
!new Date()
new Date() ? 1 : 2
new Date('2020-01-01T00:00:00Z')
new Date('2020-01-01')
new Date('2020-01-01T00:00:00')
new Date(2020, 0)
new Date(NaN, 0)
new Date(NaN) + ''
String(new Date(NaN))
String(new Date(5))
new Date(5) + 1
${'`${new Date(5)}`'}
typeof Date()
Date.parse('2020-01-01T00:00:00Z')
Date.parse('2020-01-01T00:00:00.123+05:30')
Date.parse('2020-01-01')
Date.parse('2020-01-01T00:00:00')
Date.parse('Jan 1 2020')
Date.parse('1 January 2020 00:00:00 GMT')
Date.parse('foo')
Date.parse('')
Date.parse()
new Date(new Date(5))
new Date(8.64e15 + 1)
new Date(true)
new Date(null)
new Date(undefined)
new Date('5')
new Date(1, 2, 3, 4, 5, 6, 7)
new Date(0).getTime
new Date(0).constructor === Date
Object.keys(new Date(0))
new Date(5) == 5
new Date(NaN) == 'Invalid Date'
[new Date(NaN), 1].join()
isNaN(new Date(NaN))
new Map([[new Date(0), 1]]).size`),
);
add(`new Date(1n)`, `new Date(Symbol.iterator)`, `new Date(2020, 1n)`, `Date.now()`, `Date.UTC(2020, 0)`, `new Date(0).getTime()`, `new Date(0).toISOString()`, `'abc'.toLocaleUpperCase`, `(1234.5).toLocaleString()`, `[1, 2].toLocaleString()`);

// Exceptions inside the evaluation: the whole value is not static.
add(split(String.raw`nullKey
[1, (1n + 1)] || 2
true || (1n + 1)
false && (1n + 1)
(1n + 1) || true
null ?? (1n + 1)
1 ? 2 : (1n + 1)
0 ? 2 : (1n + 1)
void (1n + 1)
typeof (1n + 1)
((1n + 1), 2)
(unknownName, 2)
[unknownName] + (1n + 1)
({ [unknownName]: (1n + 1) })
null.x
undefined[0]
null?.x
(null)?.x.y.z
(null)?.[unknownName]
null?.[1n + 1]
unknownName?.x
null?.x()
null?.(1n + 1)
undefined?.(unknownName)
(null as any)?.x
null!.x
(void 0)?.x[0]
(null?.x).y
(null?.x)?.y
null?.x?.y
one?.toFixed(1)
one?.toFixed?.(1)
one.missing?.(1)
one.missing?.x.y
text?.[0]
text?.length.toFixed
Symbol.iterator + ''
${'`${Symbol.iterator}`'}
Symbol.iterator < 1
+Symbol.iterator
1n + 1
1n < 1
1n == 1
1n === 1
+1n
BigInt(1.5)
BigInt('x')
BigInt(undefined)
BigInt('0x10') + BigInt(' 12 ') + BigInt(true)
[].at(Symbol.iterator)
[1].join(Symbol.iterator)
[Symbol.iterator].join()
[[Symbol.iterator]].toString()
String([Symbol.iterator])
new RegExp('a', 'x')
RegExp('[')
RegExp(Symbol.iterator)
'abc'.startsWith(/a/)
'abc'.includes(/a/)
'abc'.endsWith(regexp)
'abc'.indexOf(/a/)
'/a/'.includes(/a/)
regexp[['source']]
regexp[['flags']]
map[['get']]`));
// Constants that refer to each other. eslint-utils evaluates the initializer of a constant at
// every reference, so it recurses until JavaScript's stack overflows, and its try/catch, which is
// around the whole getStaticValue, answers null: nothing that was already evaluated counts. A
// reference that `||`, `&&`, `??`, `?:`, a sequence or `void` does not evaluate is never reached.
declare(String.raw`const forkA = [forkB, forkB];
const forkB = forkA + forkA;
const tri1 = [tri2, tri2];
const tri2 = { a: tri3, b: tri3 };
const tri3 = ${'`${tri1}${tri1}`'};
const selfArray = [selfArray];
const selfPair = [selfPair, selfPair];
const selfObject = { a: selfObject, b: selfObject };
const selfTemplate = ${'`${selfTemplate}${selfTemplate}`'};
const selfCall = String(selfCall) + String(selfCall);
const selfSpread = [...selfSpread, ...selfSpread];
const selfKey = { [selfKey]: 1, [selfKey]: 2 };
const selfMember = selfMember.x + selfMember.y;
const selfNew = new Map([[selfNew, selfNew]]);
const selfTest = selfTest ? selfTest : selfTest;
const selfUnary = -selfUnary - -selfUnary;
const reachedOr = false || reachedOr;
const reachedAnd = true && reachedAnd;
const reachedNullish = null ?? reachedNullish;
const reachedThen = true ? reachedThen : 'else';
const unreachedOr = true || unreachedOr;
const unreachedAnd = false && unreachedAnd;
const unreachedNullish = 1 ?? unreachedNullish;
const unreachedThen = false ? unreachedThen : 'else';
const unreachedElse = true ? 'then' : unreachedElse;
const unreachedSequence = (unreachedSequence, 5);
const unreachedVoid = void unreachedVoid;
const cycleMethod = ['abc'];
cycleMethod[cycleName]();
const cycleName = cycleName2 + cycleName2;
const cycleName2 = cycleName + cycleName;
const usedAsName = [1, 2];
const namedBy = ['abc'];
namedBy[usedAsName.length]();
const usedInCall = [1, 2];
const namedByCall = ['abc'];
namedByCall[String(usedInCall.length)]();
const deepPush0 = 'push';
${Array.from({ length: chainLength }, (_, i) => `const deepPush${i + 1} = deepPush${i};`).join('\n')}
const deepAt0 = 'at';
${Array.from({ length: chainLength }, (_, i) => `const deepAt${i + 1} = deepAt${i};`).join('\n')}`);
for (const name of ['forkA', 'forkB', 'tri1', 'tri2', 'tri3', 'selfArray', 'selfPair', 'selfObject', 'selfTemplate', 'selfCall', 'selfSpread', 'selfKey', 'selfMember', 'selfNew', 'selfTest', 'selfUnary', 'reachedOr', 'reachedAnd', 'reachedNullish', 'reachedThen', 'cycleMethod', 'cycleName']) {
  expect(name, false);
}
for (const name of ['usedAsName', 'namedBy', 'usedAsName.length']) expect(name, false);
for (const name of ['usedInCall', 'namedByCall']) expect(name, true);
for (const name of ['unreachedOr', 'unreachedAnd', 'unreachedNullish', 'unreachedThen', 'unreachedElse', 'unreachedSequence', 'unreachedVoid']) expect(name, true);

// What an exception does to the expressions around it. `throwing` are expressions whose
// evaluation throws in eslint-utils (in veslint, some of them are also something it does not
// evaluate); `notStatic` are expressions for which eslint-utils answers null without an
// exception. Alone both are "not static"; the difference shows where eslint-utils goes on after a
// null: the name of a method called on a constant (hasMutationInProperty).
const throwing = [
  // Operators.
  '1n + 1', '1n * 1.5', '+1n', '1n >>> 0n', '1n / 0n', '2n ** -1n', '-Symbol.iterator', '+Symbol.iterator', '~Symbol.iterator', `Symbol.iterator + ''`, 'Symbol.iterator * 2', 'Symbol.iterator < 1', '`${Symbol.iterator}`',
  // A property of undefined or null.
  'null.x', 'undefined[0]', '({}).missing.x', 'null.x()', 'undefined.x()', '[1].missing.x()',
  // A getter that throws, read to call it.
  'String.arguments()',
  // Functions of callAllowed that throw.
  `BigInt('x')`, 'BigInt(1.5)', 'BigInt(undefined)', 'BigInt(Symbol.iterator)', `new RegExp('[')`, `RegExp('(')`, `RegExp('a', 'x')`, 'RegExp(Symbol.iterator)', '(1).toFixed(101)', '(1).toPrecision(0)',
  '(1).toExponential(-1)', '(1).toFixed(1n)', `'a'.padEnd(Infinity)`, `'abc'.startsWith(/a/)`, `'a'.concat(Symbol.iterator)`, `'a'.at(1n)`, '[1].join(Symbol.iterator)', '[Symbol.iterator].join()', '[1].at(1n)', '[1].slice(Symbol.iterator)',
  'Number(Symbol.iterator)', 'parseInt(Symbol.iterator)', 'isNaN(1n)', 'isFinite(Symbol.iterator)', 'String.fromCharCode(1n)', 'Object.keys(null)', 'Object.entries()', 'Math.max(1n)', 'Math.abs(Symbol.iterator)', 'Map()', 'Set([])',
  // Constructors that throw, and functions of callAllowed that are not constructors.
  'new Map([1])', 'new Map(5)', 'new Set(5)', 'new Set({})', 'new BigInt(1)', `new parseInt('1')`, 'new isNaN()', `new ''.slice()`, 'new Array.isArray([])', 'new Object.keys({})',
  // What is not iterable, spread.
  '[...1]', '[...{}]', '[...null]', '[...Math]', 'Array.of(...1)',
  // A symbol in a template of String.raw.
  'String.raw`${Symbol.iterator}`',
  // Others.
  `'a'.normalize('x')`, 'String.fromCodePoint(-1)', `decodeURI('%')`, `Symbol.keyFor('a')`, '(1).toString(1)', '[1].every(1)', '[1].flat(Symbol.iterator)', 'Symbol.for(Symbol.iterator)', 'new Date(Symbol.iterator)', 'new String(Symbol.iterator)',
  'isPrototypeOf({})', `({ valueOf: 1, toString: 2 }) + 1`, '({ [{ __proto__: null }]: 1 })', '1n << 1',
];
const notStatic = [
  // No value.
  'unknownName', 'ambient', 'uninitialized', 'reassigned', 'declared', 'Klass', 'destructured', 'this', 'import.meta', '(() => 1)', '(function () {})', 'class {}', 'one++', 'one += 1', '1 in [1]', '[] instanceof Array', 'delete ({ k: 1 }).k',
  '{ m() {} }', '{ get g() { return 1; } }',
  // A call of what is not a function of callAllowed is never made.
  'undefined()', 'null()', '(5)()', `'a'()`, '[1].missing()', `({ k: 'v' }).k()`, '/a/.source()', 'declared()', `'a'.repeat(-1)`, `'a'.repeat(2)`, `'abc'.split('')`, '[1].map(String)', '[2, 1].sort()', 'Symbol()', `Symbol('a')`, 'JSON.parse("{")',
  'Date.now()', 'Object.assign({}, null)', 'Number.isInteger(1)', '({}).toString()', '/a/.test(1)', 'new Array(-1)', 'new Klass()', 'new Symbol()', 'new Promise(1)', 'new Function("(")', 'JSON`a`', 'unknownName`a`',
  // A property that is not static is not read.
  'null[unknownName]', 'undefined[ambient]',
  // A getter eslint-utils does not read.
  '/a/.unicodeSets', `/a/[['source']]`, '({}).__proto__', '[].__proto__', 'String.arguments', 'String.caller', 'RegExp.lastMatch', `RegExp['$1']`, `new Map()[['size']]`, 'new Map().keys().constructor',
  // The same getters, read to call what they give.
  '/a/.unicodeSets()', 'new Map().size()', '({}).__proto__()', 'RegExp.lastMatch()', `/a/[['flags']]()`,
];
const around = x => [
  x, `[${x}, 1]`, `[1, ${x}]`, `${paren(x)} || 1`, `1 || ${paren(x)}`, `0 && ${paren(x)}`, `null ?? ${paren(x)}`, `true ? 1 : ${paren(x)}`, `false ? 1 : ${paren(x)}`, `(${x}, 1)`, `(1, ${x})`, `void ${paren(x)}`, `typeof ${paren(x)}`, `({ a: ${x} })`,
  `\`<\${${x}}>\``, `unknownName + ${paren(x)}`, `${paren(x)} + unknownName`,
];
for (const x of [...throwing, ...notStatic]) add(around(x));
// The name of a method called on a constant: an exception there ends the evaluation of the
// constant, a name that is not static does not make the call a mutation. (The names below do not
// read another constant directly: hasMutationInProperty also takes `a[b.c]()` for a call on `b`,
// and evaluating `b` then evaluates `b.c`, which evaluates `b`: see usedAsName.)
let methods = 0;
const method = (name, isStatic) => {
  const id = `method${methods++}`;
  declare(`const ${id} = ['abc'];\n${id}[${name}]();`);
  expect(id, isStatic);
  expect(`${id}[0]`, isStatic);
};
for (const x of throwing) method(x, false);
for (const x of notStatic) method(x, true);
// Static names: of a mutating method or not.
for (const x of [`'push'`, `'sort'`, `'copyWithin'`, "`pu${'sh'}`", `['push'][0]`, `'PUSH'.toLowerCase()`, `new Map([[1, 'pop']]).get(1)`, `[...new Set(['shift'])][0]`, 'deepPush90']) method(x, false);
for (const x of [`'at'`, `'slice'`, '1', 'null', 'undefined', `['push']`, `'Push'`, `new Set(['push'])`, 'deepAt90']) method(x, true);
// A symbol is the name of no mutating method.
method('Symbol.iterator', true);
method('Symbol.asyncIterator', true);
method(`Symbol['iterator']`, true);
// Names made by calls of the functions static_builtins.v and unicode_normalization.v evaluate, and
// by callbacks.
method('String.fromCodePoint(112, 117, 115, 104)', false);
method(`'pu'.normalize() + 'sh'`, false);
method(`'a'.normalize()`, true);
method(`unescape('%70%75%73%68')`, false);
method('String.fromCodePoint(97)', true);
method('(255).toString(16)', true);
method(`[0, 'push'].find(Boolean)`, false);
method(`[0, 'at'].find(Boolean)`, true);
method(`deepPush${chainLength}`, false);
method(`Symbol.for('push')`, true);
method(`deepAt${chainLength}`, true);
add(`[deep${chainLength}, 1]`, `deep${chainLength} || 1`, `deep${chainLength} + unknownName`, `typeof deep${chainLength}`, `({ a: deep${chainLength} })`);
add(`1 || deep${chainLength}`, `(deep${chainLength}, 2)`, `void deep${chainLength}`, `true ? 1 : deep${chainLength}`, `unknownName + deep${chainLength}`);

// ---------------------------------------------------------------------------------------------
// Date: the texts Date.parse reads (V8's ISO grammar and its legacy one), the arguments of the
// constructor, and the conversions, which are in the time zone of the machine.
const dateTexts = split(String.raw`2020
2020-06
2020-06-15
2020-06-15T10:20
2020-06-15T10:20:30
2020-06-15T10:20:30.1
2020-06-15T10:20:30.123456789
2020-06-15T10:20Z
2020-06-15T10:20:30z
2020-06-15T10:20:30+05:30
2020-06-15T10:20:30-0530
2020-06-15T10:20:30+05
2020-06-15t10:20:30
2020-06-15 10:20:30
2020-06-15 10:20:30Z
2020-06-15T24:00:00
2020-06-15T24:00:01
2020-06-15T25:00
2020-06-15T10
2020-06-15T10:
2020-06-15T1:2:3
2020-6-15
2020-06-5
2020-13-01
2020-00-01
2020-02-30
2020-02-29
2019-02-29
2020-06-31
2020-06-32
+002020-06-15T00:00:00Z
-000001-01-01T00:00:00Z
-000000-01-01T00:00:00Z
+275760-09-13T00:00:00.000Z
+275760-09-13T00:00:00.001Z
-271821-04-20T00:00:00.000Z
-271821-04-19T23:59:59.999Z
+2020-06-15
12020-06-15
0099-01-01
0001-01-01T00:00:00
Jun 15, 2020
June 15 2020 10:20
15 June 2020 10:20:30 PM
15 jun 2020 12:00 am
15 jun 2020 12:00 pm
15 jun 2020 13:00 pm
Mon, 15 Jun 2020 10:20:30 GMT
Mon, 15 Jun 2020 10:20:30 GMT+0200
Mon, 15 Jun 2020 10:20:30 UTC-3
Mon Jun 15 2020 10:20:30 GMT+0200 (Central European Summer Time)
Mon Jun 15 2020 10:20:30 GMT+02:00
Mon Jun 15 2020 10:20:30 +0200
Mon Jun 15 2020 10:20:30 EST
Mon Jun 15 2020 10:20:30 EDT
Mon Jun 15 2020 10:20:30 CST
Mon Jun 15 2020 10:20:30 CDT
Mon Jun 15 2020 10:20:30 MST
Mon Jun 15 2020 10:20:30 MDT
Mon Jun 15 2020 10:20:30 PST
Mon Jun 15 2020 10:20:30 PDT
Mon Jun 15 2020 10:20:30 UT
Mon Jun 15 2020 10:20:30 Z
Mon Jun 15 2020 10:20:30 CET
6/15/2020
6/15/20
6/15/49
6/15/50
6/15/99
15/6/2020
2020/6/15
2020/06/15 10:20
06-15-2020
06.15.2020
6 15 2020
1 2 3
1 2
1
12
13
32
49
50
99
100
0
-1
2020 jun 15
jun 2020
jun 15
2020 15 jun
15 2020 jun
Jan 32 2020
Feb 30 2020
Feb 29 2019
(comment) Jun 15 2020
Jun (com (nested) ment) 15 2020
Jun 15 2020 (unclosed
Jun 15 2020 10:20:30.5
Jun 15 2020 10:20:30.1234567
Jun 15 2020 10.5
Jun 15 2020 24:00
Jun 15 2020 24:01
Jun 15 2020 10:60
Jun 15 2020 10:20:60
Jun 15 2020 1:2:3 am
Jun 15 2020 0:30 pm
Jun 15 2020 10 am
Jun 15 2020 10:20 foo
foo Jun 15 2020
Junk 15 2020
Ju 15 2020
juno 15 2020
Thu Jan 01 1970
Thu, 01 Jan 1970 00:00:00 GMT
1970-01-01T00:00:00.000+00:00
2020-06-15T10:20:30.123Z 
 2020-06-15
2020-06-15T10:20:30ZZ
2020-06-15T10:20:30+24:00
2020-06-15T10:20:30+23:59
2020-06-15T10:20:30+12:60
2020-06-15T10:20:30 +0530
2020-06-15T10:20 PM
2020-06-15Z
2020-06-15+01:00
2020-W25-1
2020-167
20200615
20200615T102030
1e3
0x10
12:30
Jun 15 2020 12:30:
Jun 15 2020 :30
Jun 15, 2020, 10:20
Jun 15 2020 GMT
Jun 15 2020 10:20 GMT-
Jun 15 2020 10:20 GMT+1
Jun 15 2020 10:20 GMT+12
Jun 15 2020 10:20 GMT+123
Jun 15 2020 10:20 GMT+1234
Jun 15 2020 10:20 GMT+12345
Jun 15 2020 10:20 GMT+1:30
2147483648
Jan 1 2147483648
Jan 99999999999999999999 2020
Jan 1 275761
Jan 1 -1
Jan 1 0
Jan 1 12
Jan 1 +2020
2020-01-01T00:00:00.
2020-01-01T00:00:00.0
Tue Nov 01 2016 02:00:00
Sun Mar 08 2020 02:30:00
Sun Nov 01 2020 01:30:00
Sun Mar 29 2020 01:30:00
Sun Oct 25 2020 01:30:00
Sun Apr 05 2020 01:45:00
Sun Oct 04 2020 02:15:00
Fri Dec 30 2011 12:00:00
Jan 1 1900 00:00:00
Jan 1 1800 00:00:00
Jul 1 2300 00:00:00
Jul 1 1950 12:00:00`);
add(dateTexts.map(text => `Date.parse(${JSON.stringify(text)})`));
add(dateTexts.filter((_, i) => i % 6 === 0).flatMap(text => [`new Date(${JSON.stringify(text)})`, `new Date(${JSON.stringify(text)}) + ''`]));
add(String.raw`Date.parse('Jun 15 2020')`, String.raw`Date.parse('Jun\t15\n2020')`, String.raw`Date.parse('\u200715 Jun 2020')`, String.raw`Date.parse('15 Jún 2020')`, `Date.parse('')`, `Date.parse(' ')`, `Date.parse('😀')`, 'Date.parse(2020)', 'Date.parse(null)', 'Date.parse([2020])', 'Date.parse(["2020-01-01"])', 'Date.parse(new Date(5000))', 'Date.parse(5n)');
const instants = ['0', '-1', '1e12', '1583650800000', '1583652600000', '1604212200000', '1604215800000', '1585443600000', '1603587600000', '1586012400000', '1601740800000', '1325239200000', '1325325600000', '-2208988800000', '-5364662400000', '4102444800000', '10413792000000', '253402300800000', '8.64e15', '-8.64e15', '-62198755200000', '-62167219200000', '-61000000000000', '86399999.9', 'NaN'];
add(instants.flatMap(t => [`new Date(${t}) + ''`, `String(new Date(${t}))`]));
const fields = ['2020, 0', '2020, 2, 8, 2, 30', '2020, 10, 1, 1, 30', '2020, 2, 29, 1, 30', '2020, 9, 25, 1, 30', '2020, 3, 5, 1, 45', '2020, 9, 4, 2, 15', '2011, 11, 30, 12', '99, 0', '100, 0', '0, 0', '-1, 0', '49, 5, 6', '2020, 13', '2020, -1', '2020, 0, 0', '2020, 0, 1, 24, 60, 60, 1000', '2020, 0, 1.9, 1.9', '2020, NaN', 'NaN, 0', '2020, Infinity', '275760, 8, 13', '275760, 8, 14', '-271821, 3, 20', '-271821, 3, 19', `'2020', '5'`, '1900, 0, 1', '1850, 0, 1', 'null, null', 'undefined, 1', '2020, 0, 1, 0, 0, 0, 0, 5', '1e8, 1e8', '2020, 1e9', '[2020], [1]'];
add(fields.flatMap(f => [`+new Date(${f})`, `new Date(${f}) + ''`]));
add('new Date({ valueOf: Boolean })', `new Date({ toString: 'x'.at })`, 'new Date([5])', 'new Date([2020, 1])', 'new Date(new Date(NaN))', 'new Date(Object(5))', `new Date(new String('2020-01-01'))`, 'new Date({})', 'new Date({ [Symbol.toPrimitive]: Number })', 'new Date({ [Symbol.toPrimitive]: String })');
add('new Date(5)[Symbol.toPrimitive]', '({ [Symbol.toPrimitive]: new Date(5)[Symbol.toPrimitive] }) + 1', '({ [Symbol.toPrimitive]: new Date(5)[Symbol.toPrimitive], valueOf: Array }) + 1', '[new Date(5)] + 1', '`${[new Date(NaN)]}`', 'new Date(5) + new Date(6)', 'new Date(5) * 2', 'new Date(5) < 6', 'new Date(5) > new Date(4)', `new Date(NaN) + 'x'`, 'new Date(5) == new Date(5)', '-new Date(5)', 'Object.keys(new Date(5))', '({ ...new Date(5) })', '[...new Date(5)]', 'typeof new Date(5)', 'new Date(5).constructor', 'Date.prototype', `Date.prototype + ''`, '+Date.prototype');
add(['toString', 'toDateString', 'toTimeString', 'toISOString', 'toUTCString', 'getTime', 'getFullYear', 'getYear', 'getMonth', 'getDate', 'getDay', 'getHours', 'getMinutes', 'getSeconds', 'getMilliseconds', 'getTimezoneOffset', 'getUTCHours', 'getUTCDay', 'toJSON', 'valueOf', 'setTime', 'setHours', 'setMonth', 'setFullYear', 'setYear', 'setUTCMinutes'].flatMap(name => ['0', '1593576000000', 'NaN'].map(t => `[1].some(Date.prototype.${name}, new Date(${t}))`)));

// The prototype objects, the properties of the builtin functions and the symbols.
add(`'a'.constructor.prototype === String.prototype`, `(5).__proto__.constructor`, `true.__proto__ === Boolean.prototype`, `(1n).__proto__ === BigInt.prototype`, `Symbol.iterator.__proto__ === Symbol.prototype`, `'a'.__proto__.__proto__ === Object.prototype`, `'a'.__proto__.__proto__.__proto__`, `'a'?.__proto__.slice === 'b'.slice`, `'a'[['__proto__']]`, `Object.prototype.__proto__`, `String.__proto__ === Function.prototype`, `Function.prototype.length`, `Function.prototype === Object.prototype`, `Array.prototype.length`, `Array.prototype + ''`, `String.prototype + 'x'`, `Number.prototype + 1`, `Boolean.prototype + 1`, `Object.prototype + ''`, `RegExp.prototype + ''`, `RegExp.prototype.source`, `RegExp.prototype.flags`, `Symbol.prototype + ''`, `BigInt.prototype + ''`, `Map.prototype + ''`, `Map.prototype.size`, `Set.prototype.size`, `[...Array.prototype]`, `[...String.prototype]`, `Object.keys(String.prototype)`, `Object.keys(Math)`, `({ ...Math })`, `({ ...String })`, `JSON + ''`, `Math + ''`, `Reflect + ''`, `Object.prototype.toString.name`, `Array.isArray(Array.prototype)`, `Array.prototype[Symbol.unscopables].flat`, `Array.prototype[Symbol.unscopables]`, `Symbol.prototype[Symbol.toPrimitive]`, `Map[Symbol.species]`, `Array[Symbol.species]`, `Array.from.length`, `String.fromCharCode.length`, `String.raw.name`, `parseInt === Number.parseInt`, `Object.is(Array.prototype.values, [][Symbol.iterator])`, `Math.max.length + Math.min.length`, `'a'.at.name + 'a'.slice.length`, `Reflect.ownKeys.length`, `JSON.stringify.length`, `Promise.all.name`, `Proxy.length`, `Proxy.prototype`, `Proxy.revocable`, `Int8Array.prototype.slice`, `Int8Array.name`, `Uint8Array.BYTES_PER_ELEMENT`, `WeakMap.prototype`, `typeof Math.max`, `typeof Math`, `Math.max + ''`, `String + ''`, `Array.prototype.at + 1`, `\`\${parseInt}\``, `Object(Symbol.iterator)[Symbol.toPrimitive]`);
add(`list[Symbol.iterator]()`, `[...list[Symbol.iterator]()]`, `[...'ab'[Symbol.iterator]()]`, `'ab'[Symbol.iterator]()`, `map[Symbol.iterator]()`, `new Set([1])[Symbol.iterator]()`, `list.values()[Symbol.iterator]()`, `list?.[Symbol.iterator]`, `({ [Symbol.iterator]: [][Symbol.iterator], length: 2, 0: 'a', 1: 'b' })`, `[...{ [Symbol.iterator]: ''[Symbol.iterator], toString: ''.at }]`, `new Set({ [Symbol.iterator]: [].entries, length: 1, 0: 'a' })`, `new Map({ [Symbol.iterator]: [].entries, length: 1, 0: 'a' })`, `[...{ [Symbol.iterator]: Object }]`, `[...{ [Symbol.iterator]: 1 }]`, `[...{ [Symbol.iterator]: null }]`, `[...{ [Symbol.iterator]: Boolean }]`, `Array.of(...{ [Symbol.iterator]: [].values })`);
add(`({ [Symbol.toPrimitive]: String }) + 1`, `({ [Symbol.toPrimitive]: String }) * 1`, `\`\${{ [Symbol.toPrimitive]: String }}\``, `({ [Symbol.toPrimitive]: Object }) + 1`, `({ [Symbol.toPrimitive]: null, valueOf: Boolean }) + 1`, `({ [Symbol.toPrimitive]: undefined, toString: Boolean }) + ''`, `({ [Symbol.toPrimitive]: 1 }) + ''`, `({ [Symbol.toPrimitive]: Symbol.for }) == Symbol.for('default')`, `({ [{ [Symbol.toPrimitive]: String }]: 1 })`, `({ [{ [Symbol.toPrimitive]: Symbol.for }]: 1 })`, `list[{ [Symbol.toPrimitive]: Number }]`, `({ [Symbol.toPrimitive]: BigInt }) + 1n`, `({ [Symbol.toPrimitive]: isNaN }) == true`, `({ __proto__: { [Symbol.toPrimitive]: String } }) + ''`);
add(`({ [Symbol.toStringTag]: 5 }) + ''`, `({ [Symbol.toStringTag]: '' }) + ''`, `({ __proto__: { [Symbol.toStringTag]: 'P' } }) + ''`, `({ toString: Object.prototype.toString, [Symbol.toStringTag]: 'X' }) + ''`, `({ toString: Date.prototype.toString }) + ''`, `Object.prototype.toString + ''`, `new Map() + ''`, `[].values() + ''`, `new Map().keys() + ''`, `'a'[Symbol.iterator]() + ''`, `({ f: [].toString }).f()`, `({ f: [].toString, join: 5 }).f()`, `({ f: [].toString, [Symbol.toStringTag]: 'T' }).f()`);
add(`'abc'.startsWith({ [Symbol.match]: 1 })`, `'abc'.startsWith({ [Symbol.match]: 0, toString: ''.at })`, `'abc'.includes({ [Symbol.match]: undefined })`, `'/a/'.includes({ __proto__: /a/, [Symbol.match]: false })`, `RegExp({ [Symbol.match]: true, source: 'a', flags: 'g', constructor: RegExp })`, `RegExp({ [Symbol.match]: true, source: 'a', flags: 'g' })`, `RegExp({ [Symbol.match]: true, source: 'a', flags: 'g', constructor: RegExp }) + ''`, `RegExp({ [Symbol.match]: true, constructor: RegExp }).constructor`, `new RegExp({ [Symbol.match]: true, source: 'b' })`);
add(`[1].concat({ [Symbol.isConcatSpreadable]: true, length: 3, 1: 'x' })`, `[1].concat({ [Symbol.isConcatSpreadable]: false, length: 1 })`, `({ f: [].concat, [Symbol.isConcatSpreadable]: true, length: 1, 0: 'z' }).f([2])`, `({ f: [].concat }).f(1)`, `({ f: [].slice, length: 3, 0: 'a', constructor: Object }).f(0, 2)`, `[].concat(Object('ab'))`, `[, 1].concat([, 2])`, `[1].concat([, ,])`);
add(`[...list, , 1]`, `[, ...list]`, `[...list, ,]`, `[, ,].length`, `[...[, 1]]`, `[, ...'']`, `[...[, ,], ,].length`);
add(`({ __proto__: null, a: 1 }).a`, `({ '__proto__': [1] }).length`, `({ ['__proto__']: [1] }).length`, `({ __proto__: null }) + ''`, `({ __proto__: String.prototype }).length`, `({ __proto__: String.prototype }) + ''`, `({ __proto__: Math }).PI`, `({ __proto__: 'a' }).length`, `({ __proto__: list })[1]`, `[...{ __proto__: list }]`, `Array.isArray({ __proto__: [] })`, `({ __proto__: new Set([1]) }).size`, `({ __proto__: /a/ }).flags`, `Object.keys({ __proto__: null, b: 1 })`, `({ ...{ __proto__: { z: 1 } } }).z`, `({ a: 1, __proto__: { a: 2 } }).a`, `({ __proto__: { __proto__: { q: 'deep' } } }).q`);

// Every builtin function called by another one: as a callback on an element and with a receiver
// of its own kind, as a conversion and as the `join` of Array.prototype.toString, whose
// result is the value.
const receivers = [
  [/^(?:Array\.prototype|%Array)/, '[3, 1, 2]'],
  [/^String\.prototype/, `Object('a b')`],
  [/^Number\.prototype/, '255'],
  [/^BigInt\.prototype/, '255n'],
  [/^Boolean\.prototype/, 'true'],
  [/^Symbol\.prototype/, 'Symbol.iterator'],
  [/^RegExp\.prototype/, '/a(b)?/g'],
  [/^Date\.prototype/, 'new Date(1593576000000)'],
  [/^(?:Map\.prototype|%Map)/, `new Map([[1, 'a'], ['ab', 2]])`],
  [/^(?:Set\.prototype|%Set)/, `new Set([1, 'ab'])`],
  [/^Promise/, 'null'],
  [/^Function\.prototype/, 'String'],
  [/^(?:Array|Object|Reflect|JSON|Math|String|Number|BigInt|Symbol|Date|Map)\./, undefined],
];
const localized = /toLocale|localeCompare/;
const builtinFunctions = builtinObjects.filter(f => typeof f === 'function').map(f => builtinName(f)).filter(expressible);
for (const name of builtinFunctions) {
  const [, receiver] = receivers.find(([pattern]) => pattern.test(name)) ?? [];
  const now = /^Date\.now$|^Date$|^Math\.random$/.test(name);
  limit_or_core(localized.test(name) ? 'locale' : now ? 'clock' : '', () => {
    add(`['a'].some(${name})`, `[[3, 1]].filter(${name})`, `[{ a: 1 }].find(${name})`);
    if (receiver !== undefined && receiver !== 'null') add(`['a b'].some(${name}, ${receiver})`, `[1].every(${name}, ${receiver})`);
    add(`({ toString: ${name} }) + ''`, `({ [Symbol.toPrimitive]: ${name} }) + ''`, `({ length: 2, 0: 'x', 1: 'y', f: [].toString, join: ${name} }).f()`);
  });
}
add(`[/a/g].filter(RegExp.prototype.test, /a/g)`, `['aa', 'b', 'a'].filter(RegExp.prototype.test, /a/g)`, `['aa', 'b', 'a'].filter(RegExp.prototype.test, /a/)`, `['x1', 'y', '22'].filter(RegExp.prototype.exec, /\\d/)`, `['k', 'z', 1].filter(Map.prototype.has, map)`, `['k', 'z', 1].filter(Set.prototype.has, set)`, `['k', 'z', 1].find(Map.prototype.get, map)`, `['b', 'a'].findIndex(Array.prototype.includes, ['a'])`, `['PI', 'x'].filter(Object.prototype.hasOwnProperty, Math)`, `[Math, 'a'].filter(Object.prototype.isPrototypeOf, Math)`, `['a', 'b'].filter(String.prototype.startsWith, 'abc')`, `[/(/, 1].filter(RegExp)`, `[1, [2], 'a'].filter(Array.isArray)`, `[{ a: 1 }, {}].map`, `[[], [1]].filter(Reflect.ownKeys)`, `[{ a: 1 }].find(Object.freeze)`, `[[2, 1]].find(Array.prototype.sort, [3, 1])`, `[[1, 2]].find(Reflect.deleteProperty)`, `({ f: [].toString, join: Object.keys }).f()`, `({ a: 1, f: [].toString, join: JSON.stringify }).f()`, `({ toString: [].join, length: 2, 0: 1, 1: 2 }) + ''`, `({ toString: [].reverse, valueOf: [].pop, length: 2, 0: 1, 1: 2 }) + ''`, `({ valueOf: [].shift, length: 2, 0: 1, 1: 2 }) + 1`, `({ valueOf: [].push }) + 1`, `({ length: 3, 0: 'c', 1: 'a', 2: 'b', f: [].toString, join: [].sort }).f()`, `({ length: 2, 0: 'c', 1: 'a', f: [].toString, join: [].toSorted }).f()`, `({ length: 2, 0: 'c', 1: 'a', f: [].toString, join: [].entries }).f()`);

// As a callback, Function gets an index as the name of a parameter (a SyntaxError); from toJSON, a key.
limit_or_core('source', () => add(`[{ x: { toJSON: Function } }].some(JSON.stringify)`, `[{ x: { toJSON: Function } }, undefined].filter(JSON.stringify).length`));

// The order of a locale, whatever the one of the process is.
add(`'ä'.localeCompare('z', 'sv')`, `'ä'.localeCompare('z', 'de')`, `'ch'.localeCompare('d', 'cs')`, `'ch'.localeCompare('d', ['xx', 'cs-CZ', 'de'])`, `'a10'.localeCompare('a9', 'en-u-kn')`, `'a10'.localeCompare('a9', 'en')`, `'a'.localeCompare('A', ['de-u-kf-upper'])`, `'阿'.localeCompare('a', 'zh-CN')`, `'a'.localeCompare('b', 'en_US')`, `'a'.localeCompare('b', ['en', ''])`, `'a'.localeCompare('b', [])`, `'a'.localeCompare('b', 'x-private')`, `'a'.localeCompare('b', 'en-u-x')`);

// Sizes: what V8 bounds, and what veslint must not refuse before.
add('(2n ** 100000n) % 1000007n', '(3n ** 200000n) % 1000003n', '(7n << 1000000n) >> 999999n', '(1n << 3000000n) > (1n << 2999999n)', '(5n ** 30000n) / (5n ** 29998n)', '((1n << 200000n) - 1n) & 255n', '-(1n << 200000n) | 1n', '(12345678901234567890n ** 3000n) % 97n', '(1n << 100000n) === (2n ** 100000n)', 'BigInt((1n << 5000n) + 1n)', '1n << 1073741824n', '(1n << 1073741823n) << 1n', '2n ** 1073741824n', '1n << 2n ** 64n', '-1n >> 2n ** 64n', '(-1n) << 1073741824n', '0n << 1073741824n', '3n ** 1073741824n', 'String(3n ** 5000n)', '`${7n ** 3000n}`.length', '(7n ** 3000n).toString(16)', '(7n ** 3000n).toString(36).length', 'Number(3n ** 5000n)', 'Number(3n ** 600n)', 'BigInt(String(3n ** 5000n)) === 3n ** 5000n');
add(`'ab'.padEnd(5000001).length`, `'ab'.padEnd(5000001).at(-1)`, `'x'.padEnd(536870888).length`, `'x'.padEnd(536870889)`, `'x'.padEnd(536870888) + 'y'`, `'x'.padEnd(536870888).slice(-3)`, `'x'.padStart(2 ** 30)`, `\`\${'x'.padEnd(300000000)}\${'x'.padEnd(300000000)}\``, `'xy'.padEnd(3000)`, `'xy'.padEnd(1200000, '0123456789').indexOf('9', 1199990)`, `'xy'.padEnd(1200000).trim()`, `'é'.padEnd(1500000, 'é').normalize('NFD').length`, `[,'ab'.padEnd(2 ** 22)].join('x').length`, `'x'.padEnd(2 ** 22).toUpperCase().length`, `encodeURIComponent('é'.padEnd(300000, 'é')).length`);
add(`({ f: [].includes, length: 3000000 }).f(undefined)`, `({ f: [].indexOf, length: 3000000 }).f(undefined)`, `({ f: [].lastIndexOf, length: 2 ** 53 - 1, 5: 'x' }).f('y', 10)`, `({ f: [].at, length: 2 ** 53, 9007199254740990: 'last' }).f(-1)`, `({ f: [].slice, length: 2 ** 40, 1099511627775: 'z' }).f(-1)`, `({ f: [].join, length: 2100000 }).f().length`, `({ f: [].toString, join: [].fill, length: 5000 }).f().length`, `new RegExp('a'.padEnd(100000, 'b')).source.length`);

// Constants that use others twice, at each of many levels; each use has objects of its own.
declare(`const twice0 = 'a';\n${Array.from({ length: 14 }, (_, i) => `const twice${i + 1} = twice${i} + twice${i};`).join('\n')}`);
declare(`const pair0 = [1];\n${Array.from({ length: 12 }, (_, i) => `const pair${i + 1} = [pair${i}, pair${i}];`).join('\n')}`);
declare(`const both0 = { a: 1 };\n${Array.from({ length: 10 }, (_, i) => `const both${i + 1} = { l: both${i}, r: both${i}, s: \`\${both${i}.l}\` };`).join('\n')}`);
declare(`const samePattern = /x/g;\nconst sameMap = new Map([[1, pair2]]);\nconst sameSet = new Set([pair2, pair2]);\nconst sameIterator = [1, 2].values();\nconst sameFrozen = Object.freeze([1]);`);
add('twice14.length', 'twice14 === twice13 + twice13', 'pair2', 'pair5[0] === pair5[1]', 'pair5 === pair5', 'pair5[0][1] === pair5[0][1]', 'pair12.length', 'both3', 'both10.l.r.l.a', 'both4.l === both4.r', 'samePattern === samePattern', 'sameMap.get(1) === sameMap.get(1)', 'sameMap', 'sameSet.size', '[...sameIterator, ...sameIterator]', '[sameFrozen, sameFrozen].every(Object.isFrozen)', 'Object.isFrozen(sameFrozen)', '[samePattern, samePattern].filter(RegExp.prototype.test, samePattern)', '[pair3, pair3].find(Array.prototype.push, pair1)', 'pair1', '[Object.is(pair1, pair1), Object.is(Math, Math)]');

// Deep expressions and long chains of constants.
declare(`const far0 = 'x';\n${Array.from({ length: 700 }, (_, i) => `const far${i + 1} = far${i};`).join('\n')}`);
const nested = (n, open, core, close) => open.repeat(n) + core + close.repeat(n);
add('far700', '[far700, far650] + 1', nested(600, '[', '', ']') + '.length', nested(400, '-(', '1', ')'), nested(400, '(1 + ', '2', ')'), `1${' + 1'.repeat(700)}`, `'a'${`.concat('b')`.repeat(300)}`, nested(300, '`${', '1', '}`'), nested(300, '{ a: ', '1', ' }').replace(/^/, '(').replace(/$/, ')') + '.a.a.a.b', nested(300, 'String(', '1', ')'), nested(500, 'true ? ', '5', ' : 0'), nested(300, '(1, ', '2', ')'));

// Conversions of numbers.
for (const radix of [2, 3, 7, 10, 16, 36]) {
  add([`'12345678901234567890123'`, `'zz9'`, `'0x1f'`, `'-101.5'`, `'9007199254740993'`, `'1'.padEnd(320, '1')`].map(text => `parseInt(${text}, ${radix})`));
  add(['0.1', '-255.75', '1e21', '1 / 3', '2 ** 60 + 0.5', '5e-324', '1.7976931348623157e308', '0.000001'].map(x => `(${x}).toString(${radix})`));
}
for (const x of ['0', '0.5', '1.005', '123.456', '1e21', '-1.45', '1e-10', '5e-324', '999999.5']) for (const f of ['toFixed(2)', 'toFixed(20)', 'toFixed(100)', 'toPrecision(3)', 'toPrecision(21)', 'toExponential()', 'toExponential(4)']) add(`(${x}).${f}`);

// randomCases adds statements made at random of all of the above. Half of the ones that throw in
// this process are left out: what is left has more values.
function randomCases(count, seed) {
  let state = seed >>> 0;
  const next = n => {
    // mulberry32
    state = (state + 0x6d2b79f5) >>> 0;
    let t = Math.imul(state ^ (state >>> 15), state | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return (((t ^ (t >>> 14)) >>> 0) / 4294967296 * n) | 0;
  };
  const pick = list => list[next(list.length)];
  const wellKnownKeys = ['iterator', 'toPrimitive', 'toStringTag', 'isConcatSpreadable', 'match', 'species'].map(key => `Symbol.${key}`);
  const functions = builtinFunctions.filter(name => !localized.test(name) && name !== 'Function' && !/^Date\.now$|^Date$|^Math\.random$|^Promise|^Proxy|Generator|Async/.test(name));
  const callable = callAllowedNames.filter(name => !name.includes('.prototype.') && name !== 'Date');
  const methods = {
    string: callAllowedNames.filter(name => name.startsWith('String.prototype.')).map(name => name.slice(17)),
    array: callAllowedNames.filter(name => name.startsWith('Array.prototype.')).map(name => name.slice(16)),
    number: ['toString', 'toFixed', 'toPrecision', 'toExponential'],
    map: ['get', 'has', 'entries', 'keys', 'values'],
    set: ['has', 'entries', 'keys', 'values'],
  };
  const names = ['a', 'b', 'length', 'size', '0', '1', '2', 'name', 'constructor', 'valueOf', 'toString', 'source', 'flags', 'lastIndex', 'join', 'prototype', '__proto__', 'index'];
  const texts = [`''`, `'a'`, `'ab'`, `'a,b'`, `'12'`, `' 7 '`, `'-0'`, `'0b11'`, `'é😀'`, `'aXbX'`, `'ß'`, `'İ'`, `'2020-02-30'`, `'Jan 5 1999'`, `'%41%'`, `'1e3'`, String.raw`'\ud800x'`, String.raw`'\n\t'`, `'constructor'`];
  const digits = ['0', '-0', '1', '-1', '2', '3', '5', '10', '16', '36', '0.5', '-1.5', '1e21', '1e-7', 'NaN', 'Infinity', '-Infinity', '255', '4294967296', '2 ** 53', '1n', '-3n', '2n ** 65n', '0n'];
  const patterns = ['/a/', '/b/g', '/(?<n>a)|x/gi', '/^$/m', '/[^a]/u', '/a+?/y', '/./s'];
  const key = depth => {
    const kind = next(8);
    if (kind < 4) return pick(names).replace(/^(?=\d)/, '');
    if (kind < 6) return `[${pick(wellKnownKeys)}]`;
    return `[${value(depth - 1)}]`;
  };
  const member = depth => {
    const k = key(depth);
    return k.startsWith('[') ? k : /^\d/.test(k) ? `[${k}]` : `.${k}`;
  };
  const fn = () => (next(3) === 0 ? pick(['String', 'Number', 'Boolean', 'Object', 'Array', 'BigInt', 'Symbol.for', 'RegExp', 'Set', 'JSON.stringify', 'Reflect.ownKeys', 'Array.from']) : pick(functions));
  const object = depth => {
    const parts = Array.from({ length: next(5) }, () => {
      const kind = next(9);
      if (kind === 0) return `...${value(depth - 1)}`;
      if (kind === 1) return `__proto__: ${value(depth - 1)}`;
      if (kind === 2) return `length: ${pick(['0', '1', '2', '3', `'2'`, '-1', '1.5'])}`;
      if (kind === 3) return `${pick(['toString', 'valueOf', '[Symbol.toPrimitive]', '[Symbol.iterator]', 'join', 'constructor', 'toJSON'])}: ${fn()}`;
      return `${key(depth)}: ${value(depth - 1)}`;
    });
    // One __proto__ only: two are a syntax error.
    let seen = false;
    return `{ ${parts.filter(part => !part.startsWith('__proto__:') || (!seen && (seen = true))).join(', ')} }`;
  };
  const array = depth => `[${Array.from({ length: next(5) }, () => (next(9) === 0 ? '' : next(8) === 0 ? `...${iterable(depth - 1)}` : value(depth - 1))).join(', ')}]`;
  const iterable = depth => pick([() => array(depth), () => pick(texts), () => `new Set(${array(depth)})`, () => `new Map([[${value(depth - 1)}, ${value(depth - 1)}]])`, () => value(depth)])();
  const args = (depth, most = 3) => Array.from({ length: next(most + 1) }, () => (next(10) === 0 ? `...${iterable(depth - 1)}` : value(depth - 1))).join(', ');
  const call = depth => {
    const kind = next(9);
    if (kind < 2) return `${pick(callable)}(${args(depth)})`;
    if (kind === 2) return `${pick(texts)}.${pick(methods.string)}(${args(depth)})`;
    if (kind === 3) return `(${value(depth - 1)} + '').${pick(methods.string)}(${pick([...texts, ...digits])})`;
    if (kind === 4) return `${array(depth)}.${pick(methods.array)}(${args(depth)})`;
    if (kind === 5) return `(${pick(digits)}).${pick(methods.number)}(${pick(['', '2', '16', '36', '7', '20'])})`;
    if (kind === 6) return `${array(depth)}.${pick(['every', 'filter', 'find', 'findIndex', 'some'])}(${fn()}${next(2) ? `, ${value(depth - 1)}` : ''})`;
    if (kind === 7) return `({ ...${object(depth)}, f: [].${pick(methods.array)} }).f(${args(depth)})`;
    return pick([() => `new Map(${array(depth)}.entries()).${pick(methods.map)}(${value(depth - 1)})`, () => `new Set(${iterable(depth)}).${pick(methods.set)}(${value(depth - 1)})`, () => `new Date(${args(depth, 4) || '5'})`, () => `new ${pick(['String', 'Number', 'Boolean', 'Object', 'RegExp', 'Set', 'Map'])}(${args(depth, 1)})`])();
  };
  function value(depth) {
    if (depth <= 0) return pick([() => pick(texts), () => pick(digits), () => pick(digits), () => pick(['null', 'undefined', 'true', 'false']), () => pick(patterns), () => pick(wellKnownKeys), () => pick(['[]', '({})', 'list', 'record', 'map', 'set', 'pair1', 'String', 'Math'])])();
    const inner = () => value(depth - 1);
    const kinds = [
      () => value(0),
      () => array(depth),
      () => `(${object(depth)})`,
      () => call(depth),
      () => call(depth),
      () => `(${inner()} ${pick(binary)} ${inner()})`,
      () => `(${pick(['typeof', '!', '-', '+', '~', 'void'])} (${inner()}))`,
      () => `(${inner()})${member(depth)}`,
      () => `(${inner()})${member(depth)}`,
      () => `\`a\${${inner()}}b\``,
      () => `(${object(depth)} ${pick(['+ 1', `+ ''`, '* 1', '== 1', '< 2'])})`,
      () => `(${inner()} ${pick(['&&', '||', '??'])} ${inner()})`,
      () => `(${inner()} ? ${inner()} : ${inner()})`,
      () => `({ ...${object(depth)}, f: [].toString, join: ${fn()} }).f()`,
      () => `(${inner()})?.${pick(['a', 'length', '[0]', '[Symbol.iterator]', 'constructor'])}`,
    ];
    return pick(kinds)();
  }
  const { parse: parseTypeScript } = reference('@typescript-eslint/parser');
  const seen = new Set();
  // In a realm of its own, which some of them change.
  const declared = `const list = [1, 2], record = { k: 'v', n: 2 }, map = new Map([[1, 'one'], ['k', [2]], [NaN, 0]]), set = new Set([1, 'a', 1, -0]), pair1 = [[1], [1]];`;
  let context;
  while (cases.length < count) {
    const code = value(1 + next(3)).replace(/^\((\{.*\})\)$/, '$1');
    if (seen.has(code) || code.length > 400 || code.includes('\n')) continue;
    try {
      new vm.Script(`(${code})`);
      parseTypeScript(`(${code});`);
    } catch {
      // Not an expression (`-1 ** 2`), or not one of TypeScript (`1n?.[0] << ([] > /b/g)`, where it
      // sees type arguments).
      continue;
    }
    seen.add(code);
    let threw = false;
    if (cases.length % 100 === 0 || context === undefined) {
      context = vm.createContext();
      vm.runInContext(declared, context);
    }
    try {
      vm.runInContext(`(${code})`, context, { timeout: 100 });
    } catch (error) {
      // A search in an array-like of 2 ** 53 elements never ends in ESLint either.
      if (error.code === 'ERR_SCRIPT_EXECUTION_TIMEOUT') continue;
      threw = true;
    }
    if (threw && next(6) !== 0) continue;
    add(code);
  }
}

// ---------------------------------------------------------------------------------------------
// The probe: a rule that asks getStaticValue for every expression statement.

// The random statements replace the others.
if (random) {
  cases.length = 0;
  randomCases(Number(process.argv[3]), Number(process.argv[4]));
}
const allDeclarations = declarations + moreDeclarations;
// The probes of the environments read the source this process made.
const source = isProbe ? fs.readFileSync(process.argv[3], 'utf8') : `${allDeclarations}${cases.map(({ code }) => `(${code});`).join('\n')}\n`;
const tagRuns = list => {
  const out = [];
  for (const item of list) {
    if (out.length > 0 && out.at(-1)[1] === item) out.at(-1)[0]++;
    else out.push([1, item]);
  }
  return out;
};

const hex = text => Array.from({ length: text.length }, (_, i) => text.charCodeAt(i).toString(16)).join(',');
const iteratorTags = new Map(
  [[][Symbol.iterator](), new Map()[Symbol.iterator](), new Set()[Symbol.iterator]()].map(iterator => [
    Object.getPrototypeOf(iterator),
    iterator[Symbol.toStringTag],
  ]),
);
const wrappers = [
  [String.prototype, String.prototype.valueOf],
  [Number.prototype, Number.prototype.valueOf],
  [Boolean.prototype, Boolean.prototype.valueOf],
  [BigInt.prototype, BigInt.prototype.valueOf],
  [Symbol.prototype, Symbol.prototype.valueOf],
];
// The strings and the BigInts with more units or digits, and longer arrays, are written as a digest
// (FNV-1a of 32 bits) and as their length.
const long = 2000;
const digest = text => {
  let h = 0x811c9dc5;
  for (let i = 0; i < text.length; i++) h = Math.imul(h ^ text.charCodeAt(i), 0x01000193) >>> 0;
  return h.toString(16);
};
const serializeNumber = n => (Object.is(n, -0) ? '-0' : String(n));
const serializeKey = key => (typeof key === 'symbol' ? serialize(key, 0) : hex(key));
// serialize writes a value like stv_test_serialize of the static_value_test.v part of rules/rules_test.v: u(ndefined),
// null, b(oolean), n(umber), s(tring, as UTF-16 units), i (BigInt), y (a well-known symbol) or
// yr (a registered one) or yu (one Symbol made), f (a builtin function) or ns (another builtin object) with its name,
// a[…] (array, h: a hole), o{…} (object; o^proto{…} when its prototype is not Object.prototype),
// r (RegExp), m{…} (Map), e[…] (Set), d (Date), w(…) (the object of a primitive) and t (an
// iterator, with what is left of it).
function serialize(value, depth) {
  if (depth > 6) return '…';
  switch (typeof value) {
    case 'undefined':
      return 'u';
    case 'boolean':
      return `b:${value}`;
    case 'number':
      return `n:${serializeNumber(value)}`;
    case 'string':
      return value.length > long ? `s#${value.length}:${digest(value)}` : `s:${hex(value)}`;
    case 'bigint': {
      const digits = String(value);
      return digits.length > long ? `i#${digits.length}:${digest(digits)}` : `i:${digits}`;
    }
    case 'symbol': {
      const key = Symbol.keyFor(value);
      if (key !== undefined) return `yr:${hex(key)}`;
      return Symbol[value.description?.slice(7)] === value ? `y:${symbolName(value)}` : `yu:${value.description === undefined ? 'none' : hex(value.description)}`;
    }
  }
  if (value === null) return 'null';
  const builtin = builtinName(value);
  if (builtin !== undefined) return `${typeof value === 'function' ? 'f' : 'ns'}:${builtin}`;
  if (typeof value === 'function') return '?:function';
  const proto = Object.getPrototypeOf(value);
  const extra = Reflect.ownKeys(value).length;
  if (Array.isArray(value) && proto === Array.prototype) {
    if (value.length > long) return `a#${value.length}`;
    const items = Array.from({ length: value.length }, (_, i) => (i in value ? serialize(value[i], depth + 1) : 'h'));
    return `a[${items.join(';')}]`;
  }
  if (proto === RegExp.prototype && extra === 1) return `r:${hex(value.source)}/${value.flags}`;
  if (proto === Map.prototype && extra === 0) {
    return `m{${[...value].map(([k, v]) => `${serialize(k, depth + 1)}=>${serialize(v, depth + 1)}`).join(';')}}`;
  }
  if (proto === Set.prototype && extra === 0) return `e[${[...value].map(v => serialize(v, depth + 1)).join(';')}]`;
  if (proto === Date.prototype && extra === 0) return `d:${serializeNumber(value.getTime())}`;
  for (const [prototype, valueOf] of wrappers) {
    if (proto !== prototype) continue;
    try {
      return `w(${serialize(valueOf.call(value), depth + 1)})`;
    } catch {
      // An ordinary object with that prototype.
    }
  }
  if (iteratorTags.has(proto) && extra === 0) {
    try {
      return `t:${iteratorTags.get(proto)}[${[...value].map(v => serialize(v, depth + 1)).join(';')}]`;
    } catch {
      return `t:${iteratorTags.get(proto)}!`;
    }
  }
  const properties = Reflect.ownKeys(value).map(key => {
    const descriptor = Object.getOwnPropertyDescriptor(value, key);
    if (!('value' in descriptor)) throw new Error('an accessor in a value');
    return `${serializeKey(key)}=${serialize(descriptor.value, depth + 1)}`;
  });
  const prototype = proto === Object.prototype ? '' : proto === null ? '^null' : `^${serialize(proto, depth + 1)}`;
  return `o${prototype}{${properties.join(';')}}`;
}

// The builtin objects as they were, for what a builtin function that another one calls adds to them
// (`[1].some([].push, Math)`): in ESLint it stays for every expression after it (static_value.v).
const builtinKeys = builtinObjects
  .map(object => [object, Reflect.ownKeys(object)])
  .filter(([object, keys]) => typeof object !== 'function' || keys.length > 2);
function restoreBuiltins() {
  for (const [object, keys] of builtinKeys) {
    const now = Reflect.ownKeys(object);
    if (now.length === keys.length) continue;
    for (const key of now) if (!keys.includes(key)) delete object[key];
  }
}

function probe() {
  const { Linter } = reference('eslint');
  const parser = reference('@typescript-eslint/parser');
  const { getStaticValue } = reference(eslintUtilsPath);
  const found = [];
  const rule = {
    create(context) {
      const globalScope = context.sourceCode.getScope(context.sourceCode.ast);
      return {
        ExpressionStatement(node) {
          const result = getStaticValue(node.expression, globalScope);
          found.push({ line: node.loc.start.line, value: result == null ? 'NULL' : serialize(result.value, 0) });
          restoreBuiltins();
        },
      };
    },
  };
  const messages = new Linter({ configType: 'flat' }).verify(
    source,
    [{ files: ['**/*.ts'], languageOptions: { parser }, plugins: { probe: { rules: { probe: rule } } }, rules: { 'probe/probe': 'error' } }],
    { filename: 'cases.ts' },
  );
  if (messages.length > 0) {
    throw new Error(`ESLint: ${JSON.stringify(messages[0])} in ${source.split('\n')[messages[0].line - 1]}`);
  }
  return found;
}

if (isProbe) {
  fs.writeFileSync(process.argv[4], JSON.stringify(probe()));
  // Array.fromAsync as a callback gives promises that nobody waits for: their steps would go on
  // (for ever, on an array-like without an end) and what they reject would be an error.
  process.exit(0);
} else {
  // Time zones with what the rules of a zone can have: none, an offset with minutes and seconds,
  // daylight saving time of the north, of the south, of half an hour and below the standard time
  // (Europe/Dublin), and a day that does not exist (Pacific/Apia).
  const environments = [
    { TZ: 'UTC', LC_ALL: 'C' },
    { TZ: 'Asia/Kolkata', LC_ALL: 'C' },
    { TZ: 'America/St_Johns', LC_ALL: 'C' },
    { TZ: 'America/New_York', LC_ALL: 'C' },
    { TZ: 'Europe/Dublin', LC_ALL: 'C' },
    { TZ: 'Australia/Lord_Howe', LC_ALL: 'C' },
    { TZ: 'Pacific/Apia', LC_ALL: 'C' },
  ];
  const folder = fs.mkdtempSync(path.join(os.tmpdir(), 'static-value-'));
  const sourceFile = path.join(folder, 'cases.ts');
  fs.writeFileSync(sourceFile, source);
  const run = promisify(execFile);
  // As many at once as processors, and three at most: each takes 600 MB.
  const runs = [];
  const waiting = [...environments.entries()];
  const work = async () => {
    for (let next = waiting.shift(); next; next = waiting.shift()) {
      const [i, env] = next;
      const valuesFile = path.join(folder, `values-${i}.json`);
      await run(process.execPath, [import.meta.filename, '--probe', sourceFile, valuesFile], {
        env: { ...process.env, LANG: env.LC_ALL, ...env },
        encoding: 'utf8',
      }).catch(error => {
        throw new Error(error.stderr.slice(0, 2000));
      });
      runs[i] = JSON.parse(fs.readFileSync(valuesFile, 'utf8'));
    }
  };
  await Promise.all(Array.from({ length: Math.min(3, os.availableParallelism()) }, work));
  fs.rmSync(folder, { recursive: true });
  const [first] = runs;
  const environmentValues = [];
  const lines = first.map((entry, i) => {
    for (const run of runs) {
      if (run.length !== first.length || run[i].line !== entry.line) throw new Error('the runs do not have the same statements');
    }
    if (runs.every(run => run[i].value === entry.value)) return entry;
    environmentValues.push(runs.map(run => run[i].value));
    return { line: entry.line, value: environmentValues.length - 1 };
  });
  const sourceLines = source.split('\n');
  const firstCase = allDeclarations.split('\n').length;
  const tagOfLine = new Map([...declaredTags, ...cases.map((entry, i) => [firstCase + i, entry.tag])]);
  const output = {
    node: process.version,
    eslintUtils: eslintUtilsVersion,
    environments,
    source,
    limits,
    // The functions eslint-utils calls (callAllowed) and the ones it gives the first argument of
    // without calling them (callPassThrough), by name.
    callAllowed: callAllowedNames,
    callPassThrough: callPassThroughNames,
    // The expression statements, in order: the ones of the declarations (their lines), then one
    // per line from `firstCase`. The value of each, or the line of environmentValues with the one
    // it has in each environment, and the limit each was written under ('' for none) as runs: a
    // count and the limit.
    declarationLines: lines.filter(entry => entry.line < firstCase).map(entry => entry.line),
    firstCase,
    values: lines.map(entry => entry.value),
    environmentValues,
    tags: tagRuns(lines.map(entry => tagOfLine.get(entry.line) ?? '')),
  };
  const caseLines = lines.filter(entry => entry.line >= firstCase);
  if (caseLines.length !== cases.length || caseLines.some((entry, i) => entry.line !== firstCase + i)) {
    throw new Error('a case is not one expression statement');
  }
  // What this file says of a statement is what eslint-utils answers.
  for (const [i, { code, isStatic }] of cases.entries()) {
    if (isStatic !== undefined && isStatic !== (caseLines[i].value !== 'NULL')) {
      const declared = allDeclarations.split('\n').find(line => line.startsWith(`${code.split('[')[0]}[`)) ?? '';
      throw new Error(`(${code}) is ${isStatic ? 'not ' : ''}static in eslint-utils ${declared}`);
    }
  }
  fs.writeFileSync(random ? process.argv[5] : path.join(root, 'tests/static_value_cases.json'), `${JSON.stringify(output)}\n`);
  const nulls = lines.filter(entry => entry.value === 'NULL').length;
  console.error(`${lines.length} statements of ${sourceLines.length} lines: ${nulls} not static, ${environmentValues.length} that depend on the environment`);
}
