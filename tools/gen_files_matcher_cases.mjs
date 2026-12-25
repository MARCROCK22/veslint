// tools/gen_files_matcher_cases.mjs [SEED [COUNT]] > tests/files_matcher_cases.json: which files a
// tsconfig.json has by get-tsconfig 4.14.8 (of build/upstream/import-x), for
// importx/files_matcher_test.v: `files`, and for each configuration the indexes of the ones it has. The
// configurations are the ones written here and others made at random. The committed file is the one of
// no arguments.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { createRequire } from 'node:module';
import { maybe, pick, random, seed } from './resolver_trees.mjs';

const plugin = path.join(import.meta.dirname, '..', 'build/upstream/import-x/node_modules/eslint-import-resolver-typescript/package.json');
const { createFilesMatcher, parseTsconfig } = createRequire(plugin)('get-tsconfig');

const [first = '1', count = '250'] = process.argv.slice(2);
seed(first);
const files = ['a.ts', 'b.tsx', 'a.js', 'a.min.js', 'a.d.ts', 'c.mts', 'd.json', '.a.ts', 'src/a.ts', 'src/b.d.ts', 'src/xa.ts', 'src/x/a.ts', 'src/x/y/a.ts', 'src/xy/a.ts', 'src/a.min.js', 'src/.h/a.ts', 'src/node_modules/m/a.ts', 'node_modules/m/a.ts', 'dist/a.d.ts', 'dist/x/a.ts', 'out/a.ts', 'src/dist/a.ts', 'src/a+b/a.ts', 'src/(g)/[id].ts', 'test/a.test.ts', 'test/x/a.test.ts', 'srcx/a.ts', '../o.ts', '../lib/a.ts'];
const names = ['src', 'a', 'x', 'y', 'dist', 'test', 'a.ts', 'a.test.ts', '*', '*', '**', '**', '**', '*.ts', '*.test.ts', '**a', 'x**', '**.ts', '?', '?.ts', 'x?', 's*c', '.h', 'a+b', '(g)', '.', '..', 'node_modules'];
const pattern = () => (maybe(0.2) ? './' : '') + Array.from({ length: 1 + Math.floor(random() * 4) }, () => pick(names)).join('/') + (maybe(0.15) ? '/' : '');
const patterns = () => Array.from({ length: Math.floor(random() * 3) }, pattern);
const written = [
  {}, { files: ['a.ts'] }, { files: [], include: ['src'] }, { include: ['src/**'] }, { include: ['src/**/*'] }, { include: ['src/**a.ts'] }, { include: ['src/x**/a.ts'] }, { include: ['**/a.ts'] }, { include: ['**a.ts'] }, { include: ['**/**/a.ts'] },
  { exclude: ['src/**/'] }, { exclude: ['**/a.ts'] }, { exclude: ['src/x**/a.ts'] }, { exclude: ['src/**/**/a.ts'] }, { exclude: ['**'] }, { exclude: ['src/x**/'] }, { exclude: ['s**/a.ts'] },
  { compilerOptions: { outDir: 'dist', declarationDir: './out' } }, { compilerOptions: { outDir: 'dist' }, exclude: [] }, { compilerOptions: { allowJs: true } }, { compilerOptions: { checkJs: true } }, { compilerOptions: { checkJs: true, allowJs: false } },
];
const made = () => {
  const out = {};
  if (maybe(0.15)) out.files = [pick(files), pick(files)];
  if (maybe(0.7)) out.include = patterns();
  if (maybe(0.6)) out.exclude = patterns();
  if (maybe(0.3)) out.compilerOptions = { ...(maybe(0.5) && { allowJs: maybe(0.7) }), ...(maybe(0.5) && { outDir: pick(['dist', './out', 'src/x']) }) };
  return out;
};
const root = path.join(fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), 'files-'))), 'project');
fs.mkdirSync(root);
const file = path.join(root, 'tsconfig.json');
const cases = [...written, ...Array.from({ length: Number(count) }, made)].map(config => {
  fs.writeFileSync(file, JSON.stringify(config));
  const matches = createFilesMatcher({ path: file, config: parseTsconfig(file) }, true);
  return [config, files.flatMap((name, i) => (matches(path.join(root, name)) ? [i] : []))];
});
fs.rmSync(path.dirname(root), { recursive: true });
process.stdout.write(`{"files":${JSON.stringify(files)},\n"cases":[\n${cases.map(entry => JSON.stringify(entry)).join(',\n')}\n]}\n`);
