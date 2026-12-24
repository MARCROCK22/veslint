// tools/gen_module_lexer_cases.mjs [SEED [COUNT]] > tests/module_lexer_cases.json: random JavaScript
// modules and what eslint-plugin-import-x 4.20.4 (of build/upstream/import-x) reads in them without a
// parser (lexModule), for importx/module_lexer_test.v. The committed file is the one of no arguments.
// With `--files LIST`, the files the lines of LIST name instead of random ones.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { maybe, pick, random, seed } from './resolver_trees.mjs';

const script = fileURLToPath(import.meta.url);
const lib = path.join(path.dirname(script), '..', 'build/upstream/import-x/node_modules/eslint-plugin-import-x/lib');
const { lexModule } = await import(path.join(lib, 'core/module-lexer.js'));
const { isMaybeUnambiguousModule } = await import(path.join(lib, 'utils/unambiguous.js'));

const names = ['a', 'b', 'Foo', '$x', '_y', 'Café', 'π', 'type', 'async', 'of', 'from', 'as', 'default', 'ns', 'typeofx'];
const strings = ["'./a'", '"./b"', "'./\\x61'", "'./\\u0062\\u{63}'", '"./from"', "'./é'", "'./\\'q'", "'./\\8'", "'./🎉'", '"./\\ud83c\\udf89"', "'./a\\\nb'", "'./\\0'"];
const spaces = [' ', ' ', ' ', ' ', '  ', '\n', '\t', ' /* c */ ', ' // x\n', ' ', '\r\n'];
const sp = () => pick(spaces);
const maybeSp = () => (maybe(0.6) ? '' : sp());
const name = () => pick(names);
const string = () => (maybe(0.7) ? pick(strings.slice(0, 5)) : pick(strings));
const list = (make, max) => Array.from({ length: Math.floor(random() * (max + 1)) }, make).join(`,${maybeSp()}`);
const specifier = () => {
  const own = maybe(0.1) ? `type ${name()}` : maybe(0.1) ? string() : name();
  return maybe(0.4) ? `${own}${sp()}as${sp()}${maybe(0.1) ? string() : name()}` : own;
};
const attributes = () => (maybe(0.15) ? pick([" with { type: 'json' }", " with { 'ty\\x70e': \"json\" }", " assert { type: 'json' }", " with { type: 'js\\u{110000}on' }"]) : '');
const expression = () => pick([
  () => '1', () => 'a + b', () => "'x'", () => '`t${a}`', () => 'function () {}', () => '() => { return 1 }', () => '/re[/]x/g',
  () => `import(${string()})`, () => `import(${sp()}${string()}${sp()})`, () => 'import(`./t`)', () => 'import(`./t${a}`)', () => 'import(a)', () => `import(${string()} + a)`,
  () => 'import.meta.url', () => `import.defer(${string()})`, () => '{ a: 1 }', () => '[1, { b }]', () => 'a / b / c', () => 'x => /y/', () => 'class {}',
])();
const wrapped = () => {
  let out = name();
  for (let i = 0; i < 3; i++) {
    out = pick([
      o => o, o => `withHoc(${o})`, o => `React.memo(${o})`, o => `(${o})`, o => `hoc(${o}, { a: [1, 2] })`, o => `connect(m)(${o})`,
      o => `${o}.bar`, o => `${o} = 1`, o => `(${o} = { b: 'c' })`, o => `${o} instanceof b`, o => `hoc(${sp()}${o}${sp()})`, o => `${o} // it's\n`,
      o => `${o} /* it's */`, o => `(${o}, b)`, o => `hoc(${o}, 'x)')`, o => `${o} => 1`, o => `new ${o}()`, o => `${o}\\u0041`, o => `hoc(${o}, \`x\`)`,
      o => `a . b (${o})`, o => `((${o}) = 1)`, o => `${o} in b`, o => `await ${o}`,
    ])(out);
  }
  return out;
};
const statement = () => pick([
  () => `import${sp()}${string()}`,
  () => `import${sp()}${name()}${sp()}from${maybeSp()}${string()}${attributes()}`,
  () => `import${sp()}*${sp()}as${sp()}${pick(['ns', 'a', 'Café'])}${sp()}from${maybeSp()}${string()}`,
  () => `import${sp()}a,${maybeSp()}*${maybeSp()}as${sp()}ns${sp()}from${maybeSp()}${string()}`,
  () => `import${maybeSp()}{${maybeSp()}${list(specifier, 3)}${maybeSp()}}${maybeSp()}from${maybeSp()}${string()}${attributes()}`,
  () => `import${sp()}a,${maybeSp()}{${list(specifier, 2)}}${maybeSp()}from${maybeSp()}${string()}`,
  () => `import type a from ${string()}`,
  () => `import defer${maybeSp()}* as ns from ${string()}`,
  () => `import source${sp()}a from ${string()}`,
  () => `import ${pick(['defer', 'source'])}${sp()}from ${string()}`,
  // The `/` after `of` opens a regular expression, or divides.
  () => `for${pick([' ', ' await '])}(${pick(['', 'const ', 'let ', 'var ', 'using ', 'await using '])}${pick(['a', 'of', '[a]', '{ a }', 'proof', 'a.of', '(a)'])}${sp()}of${maybeSp()}/'/) break`,
  () => `for (${pick(['', 'let of = 1', 'async of => {}'])};${maybeSp()}${pick(['', 'a in', 'typeof', 'a ??', 'new'])}${sp()}of / 2;) '/'`,
  () => `export${maybeSp()}{${maybeSp()}${list(specifier, 3)}${maybeSp()}}${maybeSp()}from${maybeSp()}${string()}${attributes()}`,
  () => `export${maybeSp()}{${maybeSp()}${list(specifier, 4)}${maybeSp()}}`,
  () => `export${maybeSp()}{${pick(['ns', 'a'])} as default}`,
  () => `export${maybeSp()}{${pick(['ns', 'a'])}}`,
  () => `export${maybeSp()}*${maybeSp()}from${maybeSp()}${string()}`,
  () => `export${maybeSp()}*${maybeSp()}as${sp()}${maybe(0.2) ? string() : name()}${sp()}from${maybeSp()}${string()}`,
  () => `export${sp()}default${sp()}${wrapped()}`,
  () => `export${sp()}default${sp()}${wrapped()}`,
  () => `export${sp()}default${sp()}${wrapped()}`,
  () => `export${sp()}default${sp()}${expression()}`,
  () => `export${sp()}default${sp()}${pick(['class', 'function', 'async function', 'function*'])}${sp()}${maybe(0.6) ? name() : ''}${maybeSp()}${pick(['{}', '() {}', 'extends B {}'])}`,
  () => `export${sp()}${pick(['const', 'let', 'var'])}${sp()}${pick(['a', '{ a, b: c }', '[d, ...e]', 'a = 1, b', '{ a = 1 }', 'Café', 'a, b, c'])}${maybeSp()}=${maybeSp()}${expression()}`,
  () => `export${sp()}${pick(['class', 'function', 'async function', 'function*', 'async\nfunction'])}${sp()}${name()}${maybeSp()}${pick(['{}', '() {}', 'extends B {}'])}`,
  () => `export${sp()}${pick(['enum', 'const enum', 'const /* c */ enum', 'namespace', 'module', 'interface', 'abstract class', 'using', 'await using', '@dec class', 'declare const', 'type'])} ${name()} ${pick(['{}', '= r', '= {}'])}`,
  () => `export ${name()} from ${string()}`,
  () => `${pick(['', '  ', '/* c */', ';'])}export default from ${string()}`,
  () => `const ${name()}${maybeSp()}=${maybeSp()}${expression()}`,
  () => `const x = require(${string()})`,
  () => `module.exports = ${expression()}`,
  () => `exports.${name()} = ${expression()}`,
  () => `// ${pick(['export it', "import './c'", 're-export', "it's"])}`,
  () => `/* ${pick(['export it', "import './c'", '\n export nothing', "it's"])} */`,
  () => `const s = '${pick(['export it', 'import(', '; export x'])}'`,
  () => `if (a) { ${expression()} }`,
  () => `function f() { return ${expression()} }`,
  () => `a${pick([' ', ' ', '<div>x</div>', '`', '\\', ' /* '])}`,
  () => '<div>export it</div>',
  () => '(',
  () => `/** @deprecated */`,
])();
const program = () => {
  const count = 1 + Math.floor(random() * 5);
  const ends = pick([[';\n'], ['\n'], [';\n', '\n', ';', '\r\n', '\r', ' ']]);
  return `${maybe(0.05) ? '#!/usr/bin/env node\n' : ''}${Array.from({ length: count }, () => `${maybe(0.1) ? '  ' : ''}${statement()}${pick(ends)}`).join('')}`;
};

// The answer, with the exports as ModuleInfo keeps them (lexedToFacts).
const answer = text => {
  const lexed = lexModule(text, 'a.js');
  if (lexed === null) return isMaybeUnambiguousModule(text) ? 'unread' : 'nothing';
  if (lexed.format === 'script') return 'nothing';
  const own = new Map(lexed.ownExports.map(exported => [exported, null]));
  for (const { exported, specifier } of lexed.namespaceExports) own.set(exported, specifier);
  const reexports = new Map(lexed.reexports.map(({ exported, local, specifier }) => [exported, [local, specifier]]));
  return {
    format: lexed.format,
    own: [...own],
    reexports: [...reexports].map(([exported, rest]) => [exported, ...rest]),
    imports: lexed.imports.map(i => [i.specifier, i.loc.start.line, i.loc.start.column, i.dynamic, i.starReexport]),
    default: lexed.defaultExportSourceName ? [lexed.defaultExportSourceName.name, lexed.defaultExportSourceName.isBoundName] : null,
    count: lexed.format === 'ambiguous' ? 0 : lexed.ownExports.length + lexed.namespaceExports.length + lexed.reexports.length + lexed.imports.filter(i => i.starReexport).length,
  };
};

const cases = [];
const at = process.argv.indexOf('--files');
if (at > 0) {
  for (const file of fs.readFileSync(process.argv[at + 1], 'utf8').split('\n').filter(Boolean)) {
    const text = fs.readFileSync(file, 'utf8').replace(/^﻿/, '');
    cases.push([{ file }, answer(text)]);
  }
} else {
  const [seedText = '1', countText = '3000'] = process.argv.slice(2);
  seed(Number(seedText));
  for (let i = 0; i < Number(countText); i++) {
    const text = program();
    cases.push([text, answer(text)]);
  }
}
process.stdout.write(`[\n${cases.map(item => JSON.stringify(item)).join(',\n')}\n]\n`);
