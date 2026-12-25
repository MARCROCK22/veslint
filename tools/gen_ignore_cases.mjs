// Generates tests/ignore_cases.json for globs/globs_test.v: which paths the `files` and the `ignores`
// of an ESLint configuration match, by ESLint's own @eslint/config-array (ConfigArray.isFileIgnored and getConfig) and its
// minimatch, from the ESLint installed by tests/eval_spider_byte.sh in build/eval.
// `patterns`: one pattern, and which of `paths` (as files and, with `/` at the end, as directories)
// it matches without its `!`. `lists`: the patterns of an `ignores`, and the files it ignores.
// `objects`: the `files` and the `ignores` of an object of a configuration, and the files it is for.
// The patterns are the ones written here and others made at random of their pieces (always the same:
// `SEED`, and `COUNT` of them, 800 by default). Dev-time only: run `node tools/gen_ignore_cases.mjs [<output>]`.
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';

const root = path.resolve(import.meta.dirname, '..');
const modules = path.join(root, 'build/eval/spider-byte/node_modules');
const require = createRequire(path.join(modules, 'eslint/package.json'));
const { ConfigArray } = require('@eslint/config-array');
const { Minimatch } = createRequire(require.resolve('@eslint/config-array'))('minimatch');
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
  'dist', 'dist/', 'dist/*', 'dist/**', 'dist/**/*', '/dist', './dist', '**/dist', '**/dist/', '**/dist/**', '*/dist', 'src/generated', 'src/generated/', 'src/generated/**',
  '**/*.gen.ts', '*.gen.ts', '**/*.{ts,tsx}', '**/*.d.{ts,mts}', '{src,test}/**/*.ts', 'src/{a,b}.ts', 'src/{a..c}.ts', 'src/{1..3}.ts', 'src/{01..10}.ts', 'a{b}c', 'a{b,c', 'a{b,c}}', '{a},b}', '{{a,b}}', 'x{{a,b}}y',
  '{a,{b,c}}', '{,a}b', '{}a', '{a,b}{c,d}', '${a,b}', '\\{a,b\\}', '{a\\,b,c}', '{1..9..3}', '{9..1..-4}', '{-2..2}', '{a..e..2}', '{Z..a}', '{1..b}', '{+1..+3}', '{1..9..+3}', '{1..10..02}', '{a}{b,c}', '{a{1..2}}', '{{a}{1..2}}', '{a}..{1..2}}', '{a}{1..2},b}', '{{1..2}..3}', '{a..}{b,c}', '{${1..2}}', '{{{1..2}}}', '{a}}{b,c}', '{}{a,b}', '{a},{b,c}}', '{a,b[}', '{a[,b]}', '{a[^b],[^]a}', '[a^b]', '[\\^a]', '{a,b}/{c,d}/**',
  '**', '**/', '*', '*/', '**/*', '*/**', '**/**', '**/**/a', 'a/**/b', 'a/**/b/**/c', 'a/**/**/b', '**/a/**', '**/a/*/b/**', '**/a/**/b/**/*', 'a**', '**a', 'a**b', 'a/**b/c',
  '?', '??', 'a?', '?.ts', '[ab]', '[!ab]', '[^ab]', '[a-c].ts', '[c-a]', '[]a]', '[!]a]', '[a', '[a-]', '[-a]', '[\\]]', '[a\\-c]', '[[:alpha:]]', '[[:digit:][:upper:]]', '[![:space:]]', '[[:punct:]]x', '[[:word:]]*', '[[:graph:]]', '[a[:print:]]', '[a-[:alpha:]]', '[[:nope:]]',
  '@(a|b)', '?(a|b)c', '*(a|b)', '+(a|b)', '!(a|b)', '!(a)', '!(a|b)*', 'x!(a)', '!(*.ts)', '*.!(ts)', '*.!(d).ts', 'a+(b|c)d', '@(a|@(b|c))', '!(!(a))', '*(*(a))', '@(a', 'a|b', 'a)', '()', '@()', '?()', '!()', 'x@()', '@(|a)', '+(a|)', '@(a*|b?)', '@(.)', '@(..)', '**/@(a|b)/**', 'src/!(generated)/**', 'src/!(generated)/*.ts',
  '.', '..', './a', '../a', 'a/../b', 'a/./b', 'a/..', '.*', '*.', '.a', '.*/**', '**/.*', '.?', '..*', '[.]', '[.][.]', '.[.]',
  'a//b', 'a///', '//a', '/', '//', '/**', 'a/', 'a/b/', '#a', '\\#a', '\\!a', '!a', '!!a', '!', '!#a', '!dist/', '!./a', '!src/generated/keep.ts', '\\a', '\\*', 'a\\', '\\[a]', 'a\\/b', '\\\\', '\\\\*',
  'é', '?é', '[à-ü]', '日*', '😀', '?', '[😀-😂]', '[[:alpha:]]日', 'A', 'SRC/**', ' a', 'a b', 'a,b', 'a-b', 'a+b', 'a@b', 'a!b', 'a$', 'a^b', '(a)', 'a.ts', 'a*.ts', '*a*', '*a*b*', 'a?b*',
];
const names = ['a', 'b', 'c', 'ab', 'abc', 'x', 'xa', 'src', 'dist', 'generated', '.a', '.', '..', 'a.ts', 'b.ts', 'a.d.ts', 'x.gen.ts', 'é', '日本', '😀'];
// Without `[b-a]`, a class of no characters, which is in `written`: in braces (`{a,[b-a]}`) it spoils
// the other members too, because minimatch matches them as one `@(a|[b-a])` and the class takes the
// rest of that text.
const piece = depth => {
  const kind = random();
  if (kind < 0.35) return pick(['a', 'b', 'c', 'ab', 'x', 'ts', '.ts', '.', 'd', '.d', '1', '-', ',', '|', '(', ')', '[', ']', '{', '}', '\\', '!', '@', 'é']);
  if (kind < 0.55) return '*';
  if (kind < 0.62) return '?';
  if (kind < 0.72) return `[${pick(['', '', '!', '^'])}${pick(['ab', 'a-c', '[:alpha:]', '[:digit:]x', '.', '!a', 'a-', '\\]a', '[:lower:][:graph:]'])}]`;
  if (depth > 2) return 'a';
  if (kind < 0.86) return `${pick(['@', '?', '*', '+', '!'])}(${times(1, 3, () => times(0, 2, () => piece(depth + 1)).join('')).join('|')})`;
  return `{${times(1, 3, () => times(0, 2, () => (random() < 0.15 ? `${piece(depth + 1)}/${piece(depth + 1)}` : piece(depth + 1))).join('')).join(',')}}`;
};
const segment = () => (random() < 0.3 ? '**' : random() < 0.3 ? pick(names) : times(1, 3, () => piece(0)).join(''));
const pattern = () => pick(['', '', '', '', '!', './', '/']) + times(1, 4, segment).join('/') + pick(['', '', '', '/', '/**', '/*']);
const some = (count, make) => Array.from({ length: count }, make);
const randomPatterns = some(Number(process.env.COUNT ?? 800), pattern);

const files = ['a', 'b', 'c', 'ab', 'abc', 'x', 'xa', 'xb', 'bb', 'bc', 'ac', 'bcd', 'abd', 'acbd', '.a', '.ab', 'a.ts', 'b.ts', 'c.ts', '1.ts', '02.ts', 'a.d.ts', 'x.gen.ts', '.ts', 'a.', '-', '1', '5', '-1', 'A', ']', ']a', '[a', '[a]', '(a)', 'a|b', 'a)', '()', '@(a', '@()', '?()', '{}a', 'a{b}c', '{a}', '{a,b}', 'a}', 'b}', 'a,b', '#a', '!a', '*', '\\', 'a\\', ' a', 'a b', '$', 'a$', '${a,b}', 'é', 'aé', 'ü', '日', '日本', 'a日', '😀', '😁', '\\*', 'a+b', 'a-b', 'a@b', 'a^b',
  'dist/a.ts', 'dist/a/b.ts', 'src/a.ts', 'src/b.ts', 'src/d.ts', 'src/2.ts', 'src/02.ts', 'src/x.gen.ts', 'src/dist/a.ts', 'src/generated/a.ts', 'src/generated/keep.ts', 'src/generated/deep/a.d.ts', 'src/lib/a.ts', 'src/.hidden/a.ts', 'test/a.tsx', 'a/b', 'a/c', 'a/a', 'a/.b', 'a/b/c', 'a/x/b', 'a/x/b/c', 'a/b/x/c', 'a/x/b/y/c', 'b/a/x/b/c', 'x/a/y/b/z', 'a/c/d', 'b/d/e', 'ac', 'ad', 'x/y/z', 'x/.y/z', '.git/a', '.a/b/c', 'SRC/a'];
const paths = [...files, ...files.filter((_, i) => i % 4 === 0).map(file => `${file}/`), 'src/', 'dist/', 'src/generated/', 'a/b/', 'a/b/c/', ''];

// What one pattern matches, as config-array asks minimatch (doMatch).
const matches = text => {
  const matcher = new Minimatch(text, { dot: true, flipNegate: true });
  return paths.flatMap((file, i) => (matcher.match(file) ? [i] : []));
};
const ignoredBy = ignores => {
  const array = new ConfigArray([{ ignores }], { basePath: '/project', extraConfigTypes: [] }).normalizeSync();
  return files.flatMap((file, i) => (array.isFileIgnored(`/project/${file}`) ? [i] : []));
};
// The files the sections of `{ files, ignores, … }` are for, when there is a configuration for all.
const matchedBy = (files_, ignores) => {
  const schema = { hit: { required: false, merge: 'replace', validate() {} } };
  const array = new ConfigArray([{ files: [() => true] }, { files: files_, ignores, hit: true }], { basePath: '/project', extraConfigTypes: [], schema }).normalizeSync();
  return files.flatMap((file, i) => (array.getConfig(`/project/${file}`)?.hit ? [i] : []));
};
const patterns = [...new Set([...written, ...randomPatterns])].map(text => [text, matches(text)]);
const lists = [
  ...written.map(text => [text]),
  ['dist/', '!dist/a.ts'], ['dist/**', '!dist/a.ts'], ['dist/*', '!dist/a/'], ['**/*.ts', '!src/**'], ['src/**', '!src/generated/'], ['src/**', '!src/generated/', '!src/generated/keep.ts'], ['!src', 'src'], ['src/', '!src/', 'src/a.ts'], ['**/*', '!**/*.ts'], ['**/', '!src/'], ['*', '!*/'],
  ...some(Math.ceil(randomPatterns.length / 2), () => times(2, 4, () => (random() < 0.4 ? '!' : '') + (random() < 0.5 ? pick(written) : pick(randomPatterns)))),
].map(ignores => [ignores, ignoredBy(ignores)]);

const oneOf = () => (random() < 0.15 ? '!' : '') + (random() < 0.6 ? pick(written) : pick(randomPatterns));
const objects = [
  ...written.map(text => [[text], []]),
  [['src/**'], ['**/generated/**']], [['**/*.ts'], ['src/', '!src/a.ts']], [['src/**'], ['src/generated']], [[['**/*.ts', 'src/**']], []], [[['**/*.ts', '!src/**'], 'a'], ['a.*']], [['!!a', '!!!b'], []], [['./a', '!./src/**'], ['./b']],
  ...some(Math.ceil(randomPatterns.length / 2), () => [times(1, 3, () => (random() < 0.3 ? times(1, 3, oneOf) : oneOf())), times(0, 2, oneOf)]),
].map(([files_, ignores]) => [files_, ignores, matchedBy(files_, ignores)]);

const file = process.argv[2] ?? path.join(root, 'tests/ignore_cases.json');
const lines = list => `[\n${list.map(entry => JSON.stringify(entry)).join(',\n')}\n]`;
fs.writeFileSync(file, `{"versions":${JSON.stringify({ '@eslint/config-array': version('@eslint/config-array'), minimatch: version('minimatch') })},\n"files":${files.length},"paths":${JSON.stringify(paths)},\n"patterns":${lines(patterns)},\n"lists":${lines(lists)},\n"objects":${lines(objects)}}\n`);
console.log(`${patterns.length} patterns on ${paths.length} paths, ${lists.length} lists and ${objects.length} objects on ${files.length} files; ${(fs.statSync(file).size / 1024).toFixed(0)} KiB`);
