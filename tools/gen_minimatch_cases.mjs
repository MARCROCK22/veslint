// Generates tests/minimatch_cases.json for globs/minimatch_test.v: which paths a pattern matches by
// the minimatch of eslint-plugin-import-x, with the options its rules give it, and what is-glob says
// of it, from the packages of build/upstream/import-x (see tests/upstream/README.md).
// `paths` are the paths; `options` the lists of options; `patterns` are [pattern, is-glob, per list
// of options the indexes of the paths it matches, or null when minimatch throws].
// The patterns are the ones written here and others made at random of their pieces (always the same:
// `SEED`, and `COUNT` of them, 150 by default). Dev-time only: run `node tools/gen_minimatch_cases.mjs [<output>]`.
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';

const root = path.resolve(import.meta.dirname, '..');
const modules = path.join(root, 'build/upstream/import-x/node_modules');
const require = createRequire(path.join(modules, 'eslint-plugin-import-x/package.json'));
const { Minimatch } = require('minimatch');
const isGlob = require('is-glob');
const version = name => JSON.parse(fs.readFileSync(path.join(modules, name, 'package.json'), 'utf8')).version;

// mulberry32: the same numbers on every run.
let state = Number(process.env.SEED ?? 1);
const random = () => {
  state = (state + 0x6d2b79f5) | 0;
  let t = Math.imul(state ^ (state >>> 15), 1 | state);
  t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
  return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
};
const pick = list => list[Math.floor(random() * list.length)];
const times = (min, max, make) => Array.from({ length: min + Math.floor(random() * (max - min + 1)) }, make);

const written = [
  '', '/', '//', '#a', '#*', '\\#a', '!a', '!!a', '!#a', 'a', 'a/b', './a', '../a', '..', '.', './*', '../*', '../**', '**/../*', 'a/../b', 'a/..', '*/..', '~/**', '~/*', '@/**', '@*/**', '@scope/**', '{.,..}/**', '/a/**', '/**', '/*', '**', '**/*', '**/**', '*', '**/a', '**/*.ts', '*.ts', '*.*', '.*', '.*/**', '*.{ts,js}', '?', '??.ts', '?.ts', 'a*', '*a*', 'A*', 'react*', 'react/**', '{react,react-*}', '$lib/**', '#internal/**', '#*/**',
  'a/**/b', 'a/**/b/**/c', '**/a/**', '**/a/*/b/**', '**/a/**/b/**/c/**', 'a/', 'a/*/', 'a//b', 'a///b', '*/', '**/',
  '[ab]', '[!ab]', '[a', '[]a]', '[a-c].ts', '[c-a]', '[_]', '[*]', '[[:alpha:]]', '[[:digit:]]*', '[[:print:]]', '[[:punct:]]a', '[![:space:]]', '[.]', '[.][.]', '.[.]', '[a]b', 'x[a]', 'x\\[a]', '\\a', '\\*', 'a\\', 'a\\/b',
  '@(a|b)', '?(a|b)c', '*(a|b)', '+(a|b)', '!(a|b)', '!(a)', '!(a|b)*', 'x!(a)', '!(*.ts)', '*.!(ts)', 'a+(b|c)d', '@(a|@(b|c))', '!(!(a))', '*(*(a))', '@(a', 'a|b', 'a)', '@()', '?()', '!()', '+()', 'x@()', '@(|a)', '@(a*|b?)', '@(.)', '@(..)', '!(.)', '**/@(a|b)/**', 'src/!(generated)/**', '*(?)', '+(*|.x*)', '@(.a|b)', '*(.a|b)', '!(a)b', '!(a)!(b)', '!(a@(b|c))d', '+(a|?(b))', '@(+(a))', '@(?(a|b)|c)', '+(*(a|b)|c)', '@(a|+(b|@(c|!(d))))', '@(a|@(b|@(c|@(d|@(a)))))', '!(@(a)|b)c',
  '{a,b}', '{a,b}/{c,d}', '{1..3}.ts', 'a{b}c', '{a,b', '{}a', '{,a}b', '{+1..3}.ts', '{a}{b,c}', '{a{1..2}}', '{.a,*}', 'a{,/b}', '**/{a,b}/**', '!{a,b}', '${a,b}',
  'C:/a', 'c:/a/*', '\\\\a\\b', 'é', '?é', '日*', '😀', '[[:alpha:]]日', 'a b', 'a+b', 'a.b', '(a)', 'a(b)', '(a|b)', '(?:a)', '[[]', 'a]', 'a}', 'a?', 'a.?', '](a)', '{a}', '(?!a)', '*(', 'a@(', '\\{a,b}', '\\(a|b)', '*a', '\\!a',
];
// Without `[c-a]`, a class of no characters, which is in `written`: in braces (`{a*,[c-a]}`) it spoils the
// other members too, because minimatch matches them as one `@(a*|[c-a])` and the class takes the rest of
// that text.
const names = ['a', 'b', 'c', 'ab', 'abc', 'x', 'xa', 'src', 'dist', '.a', '.', '..', 'a.ts', 'b.ts', '@scope', '~', 'é', '日本', 'A'];
const piece = depth => {
  const kind = random();
  if (kind < 0.35) return pick(['a', 'b', 'c', 'ab', 'x', 'ts', '.ts', '.', 'd', '.d', '1', '-', ',', '|', '(', ')', '[', ']', '{', '}', '\\', '!', '@', 'é', 'A']);
  if (kind < 0.55) return '*';
  if (kind < 0.62) return '?';
  if (kind < 0.72) return `[${pick(['', '', '!', '^'])}${pick(['ab', 'a-c', '[:alpha:]', '[:digit:]x', '.', '!a', 'a-', '\\]a', '[:lower:][:graph:]', 'a', '^a', '.a'])}]`;
  if (depth > 3) return 'a';
  if (kind < 0.9) return `${pick(['@', '?', '*', '+', '!'])}(${times(1, 3, () => times(0, 2, () => piece(depth + 1)).join('')).join('|')})`;
  return `{${times(1, 3, () => times(0, 2, () => (random() < 0.15 ? `${piece(depth + 1)}/${piece(depth + 1)}` : piece(depth + 1))).join('')).join(',')}}`;
};
const segment = () => (random() < 0.3 ? '**' : random() < 0.3 ? pick(names) : times(1, 3, () => piece(0)).join(''));
const pattern = () => pick(['', '', '', '', '!', './', '/', '../']) + times(1, 4, segment).join('/') + pick(['', '', '', '/', '/**', '/*']);

const paths = ['', '/', '.', '..', './', '../', 'a', 'b', 'c', 'ab', 'abc', 'abcd', 'bb', 'ac', 'acd', 'x', 'xa', 'xb', 'A', 'Ab', '.a', '.ab', '..a', 'a.ts', 'b.ts', 'A.TS', '1.ts', '2.ts', 'a.d.ts', '.ts', 'a.', '-', '1', ']', ']a', '[a', '[a]', '_', '(a)', 'a|b', 'a)', '()', '@()', '?()', '+()', 'x@()', 'a{b}c', '{a,b}', 'a}', '#a', '!a', '*', '\\', 'a\\', 'a b', '$', '${a,b}', 'é', 'aé', '日', '日本', 'a日', '😀', '\\*', 'a+b', 'a.b', 'a-b',
  './a', '../a', '../../a', './a/b', '../a.ts', './.a', './a/.b', 'a/./b', 'a/../b', 'a//b', 'a/', 'a/b/', '/a', '/a/b', '/a/.b/c', '/a/b.ts', '//a/b', 'a/b', 'a/c', 'b/c', 'a/.b', 'a/b/c', 'a/x/b', 'a/x/b/c', 'a/b/x/c', 'a/x/b/y/c', 'b/a/x/b/c', 'x/a/y/b/z/c/w', 'src/a.ts', 'src/generated/a.ts', 'src/lib/a.ts', 'src/.hidden/a.ts', 'react', 'react-dom', 'react/jsx-runtime', '@scope/pkg', '@scope/pkg/a', '@/a', '@/a/b', '~/a', '~a', '$lib/a', '#internal/a', '#a/b', 'C:/a', 'c:/a/b'];
const options = [{ nocomment: true }, { dot: true }, { dot: true, nocomment: true, windowsPathsNoEscape: true }, { matchBase: true, nocomment: true }, {}, { nocase: true }, { nonegate: true, nobrace: true, noglobstar: true, noext: true }, { flipNegate: true }, { partial: true, dot: true }];

const matches = (text, list) => {
  try {
    const matcher = new Minimatch(text, { ...list, platform: 'linux' });
    return paths.flatMap((file, i) => (matcher.match(file) ? [i] : []));
  } catch {
    return null;
  }
};
const patterns = [...new Set([...written, ...Array.from({ length: Number(process.env.COUNT ?? 150) }, pattern)])].map(text => {
  // The options that only the generated cases try go round, to keep the file small.
  const lists = options.map((list, i) => (i < 4 || written.includes(text) ? matches(text, list) : null));
  return [text, isGlob(text), options.map((list, i) => (lists[i] === null ? (matches(text, list) === null ? 'throws' : null) : lists[i]))];
});
const file = process.argv[2] ?? path.join(root, 'tests/minimatch_cases.json');
fs.writeFileSync(file, `{"versions":${JSON.stringify({ minimatch: version('minimatch'), 'is-glob': version('is-glob') })},\n"options":${JSON.stringify(options)},\n"paths":${JSON.stringify(paths)},\n"patterns":[\n${patterns.map(entry => JSON.stringify(entry)).join(',\n')}\n]}\n`);
console.log(`${patterns.length} patterns on ${paths.length} paths with ${options.length} lists of options; ${(fs.statSync(file).size / 1024).toFixed(0)} KiB`);
