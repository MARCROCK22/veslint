// Dev-time: compares css/ (tools/css_dump.v) with css-tree, as @eslint/css calls it: the tree with its
// locations, the comments and the parsing errors, in order; and what the lexer says of every
// declaration and at-rule, and of values given as texts to properties they are not of. The texts: the
// stylesheets of build/upstream/css-corpus, css-tree's own fixtures (build/upstream/csstree, whose
// declarations, values, selectors… are put in a stylesheet), the cases of the css/* rules and the ones of
// other rules on .css files, with their fixtures, a list of odd ones, and pieces of all of them cut and
// mixed with a fixed seed. And with the two customSyntax of tailwind-csstree, the texts of tests/css-lint/
// tailwind.mjs and one of every eight of those stylesheets.
// `V=<path to v> node tools/css_diff.mjs [number of mixed texts]`; with TEXTS=<file> it only writes there
// the stylesheets, for tests/css-lint/compare.mjs.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { createRequire } from 'node:module';
import { pathToFileURL } from 'node:url';
import { tailwindSyntax, tailwindTexts } from '../tests/css-lint/tailwind.mjs';

const root = path.resolve(import.meta.dirname, '..');
const upstream = path.join(root, 'build/upstream');
const require = createRequire(path.join(upstream, 'css-deps/x.js'));
const { fork, parse, toPlainObject, tokenTypes, lexer, walk } = await import(pathToFileURL(require.resolve('@eslint/css-tree')));
const { default: definitions } = await import(pathToFileURL(require.resolve('@eslint/css-tree/definition-syntax-data')));
const tailwind = await import(pathToFileURL(path.join(upstream, 'css-deps/node_modules/tailwind-csstree/dist/index.js')));
// The languages by name: css-tree's, and with the customSyntax as CSSLanguage takes it.
const languages = { '': { parse, toPlainObject, lexer } };
for (const name of ['tailwind3', 'tailwind4']) languages[name] = fork(tailwind[name](definitions));

const inputs = [];
const seen = new Set();
const add = (mode, css, property, syntax) => {
  // JSON goes to the port as UTF-8: a text with half a surrogate pair cannot.
  if (!css.isWellFormed()) return;
  const key = mode + '\0' + css + '\0' + property + '\0' + syntax;
  if (seen.has(key)) return;
  seen.add(key);
  inputs.push({ mode, css, property, syntax });
};
const walkFiles = (dir, ext, each) => {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const file = path.join(dir, entry.name);
    if (entry.isDirectory()) walkFiles(file, ext, each);
    else if (entry.name.endsWith(ext)) each(file);
  }
};

const sheets = [];
walkFiles(path.join(upstream, 'css-corpus/node_modules'), '.css', file => sheets.push(fs.readFileSync(file, 'utf8')));
const files = sheets.length;
walkFiles(path.join(upstream, 'csstree/fixtures/ast'), '.json', file => {
  const context = path.basename(path.dirname(file));
  const texts = [];
  const collect = value => {
    if (Array.isArray(value)) return value.forEach(collect);
    if (!value || typeof value !== 'object') return;
    if (typeof value.source === 'string') texts.push([value.source, value.options]);
    for (const [key, child] of Object.entries(value)) if (key !== 'ast') collect(child);
  };
  collect(JSON.parse(fs.readFileSync(file, 'utf8')));
  for (const [text, options] of texts) {
    sheets.push(text);
    if (context === 'declaration' || context === 'declarationList') sheets.push(`a{${text}}`);
    if (context === 'value') {
      sheets.push(`a{b:${text}}`, `a{--b:${text}}`, `@x ${text};`);
      add('value', text);
    }
    if (context === 'selector' || context === 'selectorList') sheets.push(`${text}{}`, `a{${text}{}}`, `@scope (${text}) to (${text}){}`);
    if (context === 'mediaQuery') sheets.push(`@media ${text}{}`, `@container ${text}{}`, `@supports ${text}{}`, `@import "a" ${text};`);
    if (context === 'atrulePrelude') sheets.push(`@${options?.atrule ?? 'x'} ${text};`, `@${options?.atrule ?? 'x'} ${text}{}`);
    if (context === 'block') sheets.push(`a ${text}`);
  }
});
for (const rule of fs.readdirSync(path.join(root, 'tests/rules/css'))) {
  for (const c of JSON.parse(fs.readFileSync(path.join(root, 'tests/rules/css', rule, 'upstream.json'), 'utf8')).cases) sheets.push(c.code);
}
for (const rule of fs.readdirSync(path.join(root, 'tests/rules/unicorn')).sort()) {
  const file = path.join(root, 'tests/rules/unicorn', rule, 'upstream.json');
  if (!fs.existsSync(file)) continue;
  for (const c of JSON.parse(fs.readFileSync(file, 'utf8')).cases) if (c.language === 'css/css') sheets.push(c.code);
}
for (const plugin of ['@eslint-community', '@stylistic', 'import-x', 'no-restricted-syntax', 'unicorn']) {
  walkFiles(path.join(root, 'tests/rules', plugin), '.css', file => sheets.push(fs.readFileSync(file, 'utf8')));
}
sheets.push('', ' ', '\n', '/*', '/**/', '/*/', '/*!a*/', '<!-- a{} -->', '\u{feff}a{b:c}', '\u{feff}', '\u{fffe}a{}', 'a{b:c', 'a{b:"c', "a{b:'c\nd'}", 'a{b:url(c d)}', 'a{b:url(c', 'a{b:url( "c" )}',
  'a{b:url(\\', 'a{b:"\\', 'a{b:"\\"', 'a{b:"c\\\nd"}', 'a{b:"c\\\r\nd"}', 'a{b:"\\41 \\0 \\d800 \\110000 \\1f600 x"}', 'é{ü:ö}', '😀{b:"😀" c}', '.\\😀{b:c}', 'a\r\n{\rb:\fc\n}', '}', 'a{}}', 'a{)}', 'a{(}', 'a[b{}', '@', '@a',
  '@a{', '@a b{c:d}', '@a{b:c}', '@a{b{c:d}}', '@a{@b{c:d}}', 'a{@media{b:c}}', 'a{@media{b{c:d}}}', 'a{@layer x{b:c;d{e:f}}}', 'a{b{c:d}}', 'a{b:c{d:e}}', 'a{b:hover{c:d}}', 'a{b:hover (c){c:d}}', 'a{*b:c}', 'a{*b c{d:e}}', 'a{+b:c}', 'a{+b{c:d}}', 'a{&b:c}', 'a{& b{c:d}}', 'a{#b:c}', 'a{$b:c}', 'a{/b:c}', 'a{//b:c}', 'a{;}', 'a{;;b:c}', 'a{b;c:d}',
  'a{b:c!important}', 'a{b:c ! important}', 'a{b:c!ie}', 'a{b:c!}', 'a{b:c!!}', 'a{--b:}', 'a{--b: }', 'a{--b:{c:d}}', 'a{--b:c!important}', 'a{--b:c!d;}', 'a{b:}', 'a{b:;}', 'a{b:var(--c)}', 'a{b:var(--c,)}', 'a{b:var(--c, )}', 'a{b:var(--c,d!e)}', 'a{b:var(c d)}', 'a{b:var()}', 'a{b:expression(c;d)}', 'a{b:EXPRESSION(c)}', 'a{b:c(expression(d))}',
  'a{b:u+1}', 'a{b:U+1-2}', 'a{b:u+??????}', 'a{b:u+???????}', 'a{b:u+1?}', 'a{b:u+0-fffffff}', 'a{b:u+zz}', 'a{b:u+1x}', 'a{b:u+a-}', 'a{b:u+}', 'a{b:u + 1}', 'a{b:1+2}', 'a{b:1 + 2}', 'a{b:calc(1 + -2)}', 'a{b:calc(1 - (2 +3))}', 'a{b:-}', 'a{b:+ }', 'a{b:#}', 'a{b:# c}', 'a{b:%}', 'a{b:1%2}', 'a{b:1e3 1e+3 1e-3x 1.5.5 .5 +.5 -.5e}', 'a{b:[c] (d) {e}}',
  '*|a{}', '|a{}', 'a|b{}', '*a{}', 'a|{}', '.{}', '. a{}', '#{}', '# a{}', '.5a{}', '1%{}', '1{}', '50.5%{}', 'a>b+c~d{}', 'a > {}', '>a{}', 'a /deep/ b{}', 'a /deep b{}', 'a,{}', 'a,,b{}', ',{}', '[a]{}', '[ a = b i ]{}', '[a="b"]{}', '[a=1]{}', '[a!=b]{}', '[*|a]{}', '[*|a|=b]{}', '[|a]{}', '[a|b]{}', '[a|=b]{}', '[*=b]{}', '[a b c]{}', '[]{}', '[a',
  ':a{}', '::a{}', ':a(){}', ':a( ){}', ':is(){}', ':is( ){}', ':is(a,b){}', ':is(a,){}', ':not( a ) b{}', ':lang(a,"b",*){}', ':lang(a b){}', ':dir(a){}', ':dir(a b){}', '::part(a b){}', '::part(a,b){}', '::slotted(a){}', '::slotted(a,b){}', ':host(a) b{}', ': a{}', ':::a{}', ':1{}', ':x({;}){}',
  ...['2n+1', '2n + 1', '-n+3', 'n', '+n', '-n', '+ n', 'n-1', 'n- 1', 'n -1', 'n - 1', '-n-1', '-n- 1', '2n-1', '2n- 1', '2n -1', '+2n+1', '-2n', '2', '+2', '-2', '2.5', '2n+', '2n+ +1', 'odd', 'EVEN', 'odd of a', '2n+1 of a, b', 'x', '2x', 'n+1x', 'n-x', '2n-x', '', '+', '2N+1', '\\n', 'né', '-é'].map(nth => `:nth-child(${nth}){}`),
  ...['(a)', '(a:1)', '(a:1/2)', '(a:1 / 2)', '(a: 1 /2)', '(a:1px)', '(a:b)', '(a:calc(1))', '(a:calc(1)/2)', '(a:"b")', '(a:1 b)', '(a<1)', '(a<=1px)', '(1<a<=2)', '(1 < a)', '(a=1)', '(a = 1px)', '(a>calc(1)/2)', '(calc(1) < a)', '(calc(1) < a < calc(2)/3)', 'a', 'not a', 'only a and (b)', 'a and (b) and (c)', 'a and', 'a or (b)', 'not (a)', '(a) and (b)', '((a) or (b))', '(not (a))', '(a b)', '((a b))', 'a(b)', '(a', '()', '(1)', 'a, b', 'a,,b', ',', 'a,', '"a"', '1', 'screen (a)', 'not', 'only', 'only screen and', '(a:b) c', '{}', '(a:selector(b))', 'selector(a b)', 'selector(a,b)', 'selector()', 'font-tech(a)', 'font-format("a")', 'font-format(a b)', 'font-format(1)', 'at-rule(@a)', 'at-rule(a)', 'named-feature(a)', 'env(a)', 'style(a)', 'style(--a:b)', 'style(a:b)', 'style(a:b;c)', 'style(1)', '(a:b;c:d)', '(--a:b)', '(a:b) or (c:d!important)', '(a:(b))', 'x(y)', 'x(y;z)', 'x({', 'x', 'x (a)', 'none (a)', 'x y (a)'].flatMap(q => ['media', 'container', 'supports'].flatMap(at => [`@${at} ${q}{}`, `@${at} ${q}`, `@${at} ${q};a{}`, `@import "a" ${at === 'supports' ? `supports(${q})` : q};`])),
  ...['', 'a', 'a.b', 'a.b.c,d', 'a .b', 'a,', ',a', 'a b', '1', 'a.1', 'a.'].flatMap(l => [`@layer ${l};`, `@layer ${l}{}`, `@import "a" layer(${l});`, `@import url(a) layer(${l}) supports(b:c) screen;`]),
  '@import a;', '@import url(a);', '@import url("a") layer;', '@import "a" layer supports(display:grid) screen and (b);', '@import "a" LAYER (b);', '@import a(b);', '@import;', '@import "a" 1;', '@import "a"{b:c}',
  '@scope{}', '@scope (a){}', '@scope (a) to (b){}', '@scope to (b){}', '@scope (a) to b{}', '@scope (a) b (c){}', '@scope (1) to (){}', '@scope (a{}', '@scope(a)to(b){a{b:c}}', '@page{}', '@page :first{}', '@page a:left,b{c:d;@top-left{e:f}}', '@font-face{a:b}', '@font-face x{a:b}', '@FONT-FACE{a:b}', '@nest a &{b:c}', '@starting-style{a:b}', 'a{@starting-style{b:c}}', '@charset "a";', '@keyframes a{from{b:c}50%,to{d:e}}', '@x (a;b){c:d}', '@x a}b', '@x "a', '@x;a{b:c}', '@x a,b:c{}', '@x url(a b);', '@property --a{b:"c"}');
for (const sheet of sheets) {
  add('sheet', sheet);
  add('match', sheet);
}

// Pieces cut at tokens' ends and mixed, with a fixed seed.
let state = 0x2545f491;
const random = max => {
  state ^= state << 13;
  state ^= state >>> 17;
  state ^= state << 5;
  return (state >>> 0) % max;
};
const small = sheets.slice(files).filter(s => s.length > 0);
const big = sheets.slice(0, files).filter(s => s.length > 0);
const symbols = ['{', '}', '(', ')', '[', ']', ';', ':', ',', ' ', '\n', '\r\n', '\f', '"', "'", '\\', '/*', '*/', '!', '@', '#', '.', '&', '>', '+', '-', '*', '/', '|', '%', 'u+', 'url(', '\0', '\u{1}', 'é', '😀', '1', 'a', '--a', '<!--', '-->', '!important', '\\61 '];
const piece = () => {
  const from = random(4) ? small[random(small.length)] : big[random(big.length)];
  const start = random(from.length);
  return from.slice(start, start + 1 + random(60));
};
const mixed = Number(process.argv[2] ?? 40000);
for (let i = 0; i < mixed; i++) {
  const parts = [];
  for (let n = 1 + random(4); n > 0; n--) parts.push(piece(), random(3) ? symbols[random(symbols.length)] : '');
  if (random(3) === 0) parts.unshift('a{b:c;');
  add('sheet', parts.join(''));
  if (i % 4 === 0) add('match', parts.join(''));
}
if (process.env.TEXTS) {
  fs.writeFileSync(process.env.TEXTS, JSON.stringify(inputs.filter(input => input.mode === 'sheet').map(input => input.css)));
  process.exit();
}
const some = inputs.filter((input, index) => input.mode === 'sheet' && index % 8 === 0).map(input => input.css);
for (const css of [...tailwindTexts(mixed / 4), ...some]) {
  for (const name of ['tailwind3', 'tailwind4']) {
    add('sheet', css, undefined, name);
    add('match', css, undefined, name);
  }
}

// Every property with values of its own and of others: those of the corpus, and of css-tree's tests of
// its definitions.
const values = new Map();
for (const sheet of sheets) {
  let tree;
  try {
    tree = parse(sheet, { positions: true });
  } catch {
    continue;
  }
  walk(tree, node => {
    if (node.type !== 'Declaration' || node.property.startsWith('--')) return;
    const text = sheet.slice(node.value.loc.start.offset, node.value.loc.end.offset);
    if (text.length < 200) values.set(node.property.toLowerCase(), (values.get(node.property.toLowerCase()) ?? new Set()).add(text));
  });
}
const definitionTexts = [];
for (const dir of ['definition-syntax-match', 'definition-syntax']) {
  walkFiles(path.join(upstream, 'csstree/fixtures', dir), '.json', file => {
    const collect = value => {
      if (typeof value === 'string' && value.length < 200) definitionTexts.push(value);
      else if (value && typeof value === 'object') Object.values(value).forEach(collect);
    };
    collect(JSON.parse(fs.readFileSync(file, 'utf8')));
  });
}
const properties = Object.keys(lexer.properties).sort();
const all = [...new Set([...[...values.values()].flatMap(set => [...set]), ...definitionTexts])];
for (const [property, texts] of values) for (const text of texts) add('text', text, property);
for (const property of properties) for (let n = 0; n < mixed / 800; n++) add('text', all[random(all.length)] + (random(8) ? '' : ` ${all[random(all.length)]}`), property);

// The same JSON as tools/css_dump.v.
const place = p => [p.offset, p.line, p.column];
const nodeJson = node => {
  if (Array.isArray(node)) return node.map(nodeJson);
  if (!node || typeof node !== 'object') return node;
  const out = {};
  for (const [key, value] of Object.entries(node)) out[key] = key === 'loc' ? value && [...place(value.start), ...place(value.end)] : nodeJson(value);
  return out;
};
const names = new Map([[tokenTypes.Function, '()'], [tokenTypes.LeftCurlyBracket, '{}'], [tokenTypes.LeftParenthesis, '()'], [tokenTypes.LeftSquareBracket, '[]'], [tokenTypes.RightCurlyBracket, '{}'], [tokenTypes.RightParenthesis, '()'], [tokenTypes.RightSquareBracket, '[]']]);
const sheet = (css, { parse, toPlainObject }) => {
  const errors = [];
  const comments = [];
  try {
    const tree = toPlainObject(
      parse(css, {
        positions: true,
        onComment: (value, loc) => comments.push([value, ...place(loc.start), ...place(loc.end)]),
        onParseError: e => errors.push([e.message, e.offset, e.line, e.column]),
        onToken(type, start, end, index) {
          const opens = this.isBlockOpenerTokenType(type);
          if ((!opens && !this.isBlockCloserTokenType(type)) || this.getBlockTokenPairIndex(index) !== -1) return;
          errors.push([opens ? `Missing closing ${names.get(type)[1]}` : `Missing opening ${names.get(type)[0]}`, ...place(this.getRangeLocation(start, end).start)]);
        },
      }),
    );
    return { errors, comments, tree: nodeJson(tree) };
  } catch (e) {
    return { errors: [[e.message, e.offset, e.line, e.column]] };
  }
};
const value = css => {
  try {
    return nodeJson(toPlainObject(parse(css, { context: 'value', positions: true })));
  } catch {
    return { error: true };
  }
};

// The lexer.
const kindOf = error => {
  if (!error) return 'no_error';
  if (error.name === 'SyntaxMatchError') return 'mismatch';
  if (error.name === 'SyntaxReferenceError') return 'unknown_name';
  if (error.name === 'UnsupportedMatchingTree') return 'unsupported';
  if (error.message.endsWith('should not contain a prelude')) return 'extra_prelude';
  if (error.message.endsWith('should contain a prelude')) return 'missing_prelude';
  if (error.message.endsWith('has no known descriptors')) return 'no_descriptors';
  return error.message.includes('custom properties') ? 'custom_property' : error.message;
};
const resultJson = (label, { error }) => {
  const kind = kindOf(error);
  if (kind !== 'mismatch') return [label, kind];
  const { start, end } = error.loc;
  return [label, kind, error.syntax, error.css, error.mismatchOffset, error.mismatchLength, start.line, start.column, end.line, end.column];
};
const matches = (css, { parse, toPlainObject, lexer }) => {
  let tree;
  try {
    tree = toPlainObject(parse(css, { positions: true }));
  } catch {
    return [];
  }
  const out = [];
  const visit = (node, parent, grandparent) => {
    if (node.type === 'Declaration' && !node.property.startsWith('--')) {
      if (grandparent?.type === 'Atrule') out.push(resultJson(node.property, lexer.matchAtruleDescriptor(grandparent.name, node.property, node.value)));
      const match = lexer.matchProperty(node.property, node.value);
      out.push(resultJson(node.property, match));
      if (!match.error && node.property === 'font' && node.value.type === 'Value') out.push(node.value.children.findIndex(child => match.isProperty(child, 'font-size')));
    }
    if (node.type === 'Atrule') out.push(resultJson(`@${node.name}`, lexer.matchAtrulePrelude(node.name, node.prelude)));
    for (const key of ['prelude', 'condition', 'left', 'middle', 'right', 'root', 'limit', 'nth', 'selector', 'declaration', 'name', 'variant', 'value', 'block', 'children']) {
      const child = node[key];
      if (Array.isArray(child)) for (const c of child) visit(c, node, parent);
      else if (child && typeof child === 'object' && child.type) visit(child, node, parent);
    }
  };
  try {
    visit(tree);
  } catch (e) {
    return e.message;
  }
  return out;
};
const expectedOf = ({ mode, css, property, syntax = '' }) => {
  if (mode === 'sheet') return sheet(css, languages[syntax]);
  if (mode === 'value') return value(css);
  if (mode === 'match') return matches(css, languages[syntax]);
  return [resultJson(property, lexer.matchProperty(property, css))];
};
console.warn = () => {}; // [csstree-match] BREAK after 150000 iterations

const work = fs.mkdtempSync(path.join(os.tmpdir(), 'css-diff-'));
const syntaxes = ['tailwind3', 'tailwind4'].map(name => ({ mode: 'syntax', name, syntax: tailwindSyntax(tailwind[name], definitions) }));
fs.writeFileSync(path.join(work, 'inputs.jsonl'), [...syntaxes, ...inputs].map(i => JSON.stringify(i)).join('\n') + '\n');
const v = process.env.V ?? 'v';
// A V built from its C sources has no libgc.a: V compiles the collector.
const libgc = path.join(path.dirname(v), 'thirdparty/tcc/lib/libgc.a');
const bundled = path.isAbsolute(v) && !fs.existsSync(libgc) ? ['-d', 'use_bundled_libgc'] : [];
execFileSync(v, [...bundled, '-prod', '-o', path.join(work, 'dump'), path.join(root, 'tools/css_dump.v')], { cwd: root, stdio: 'inherit' });
let start = Date.now();
const actual = execFileSync(path.join(work, 'dump'), [path.join(work, 'inputs.jsonl')], { maxBuffer: 2 ** 31 - 1 }).toString().split('\n');
console.log(`port: ${Date.now() - start} ms`);
start = Date.now();
let failures = 0;
const first = (a, e) => {
  let i = 0;
  while (i < a.length && a[i] === e[i]) i++;
  return Math.max(0, i - 150);
};
let withErrors = 0;
let mismatches = 0;
const counts = {};
inputs.forEach((input, i) => {
  const e = JSON.stringify(expectedOf(input));
  counts[input.mode] = (counts[input.mode] ?? 0) + 1;
  if (input.mode === 'sheet' && !e.startsWith('{"errors":[]')) withErrors++;
  if (input.mode === 'text' && e.includes('"mismatch"')) mismatches++;
  const a = actual[i] ?? '(nothing)';
  if (a === e) return;
  failures++;
  if (failures > 25) return;
  const at = first(a, e);
  console.log(`DIFF ${input.mode} ${input.property ?? input.syntax ?? ''} ${JSON.stringify(input.css).slice(0, 300)}\n  port:     ${a.slice(at, at + 400)}\n  css-tree: ${e.slice(at, at + 400)}`);
});
console.log(`css-tree: ${Date.now() - start} ms`);
console.log(`${inputs.length} texts ${JSON.stringify(counts)} (${files} stylesheets, ${withErrors} with errors, ${mismatches} values that do not match): ${failures} different`);
fs.rmSync(work, { recursive: true });
process.exit(failures ? 1 : 0);
