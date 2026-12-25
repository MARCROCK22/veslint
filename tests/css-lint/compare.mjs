// compare.mjs VESLINT TEXTS: what every rule of @eslint/css says of many stylesheets, with ESLint 10.17.0
// and with veslint: the problems, their order, positions, fixes and suggestions. TEXTS is a JSON list of
// stylesheets (`TEXTS=<file> node tools/css_diff.mjs`: the published ones of build/upstream/css-corpus,
// css-tree's fixtures, the cases of the rules, and pieces of them mixed). Each is linted with the default
// options and `tolerant`, and with other options. The ones some rule crashes on in ESLint are left out.
// It is not part of `make test`: it needs build/upstream/css-deps and bun.
import { execFileSync, spawn, spawnSync } from 'node:child_process';
import fs from 'node:fs';
import { createRequire } from 'node:module';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(here, '../..');
const deps = path.join(root, 'build/upstream/css-deps/node_modules');
const sets = { tolerant: true, strict: false };

function configuration(tolerant) {
  const options = file => JSON.parse(fs.readFileSync(path.join(root, 'tests/rules/css', file, 'options.json'), 'utf8'));
  const others = {
    'no-invalid-properties': options('no-invalid-properties/unknown-variables'),
    'prefer-logical-properties': options('prefer-logical-properties/allow'),
    'relative-font-units': options('relative-font-units/allow'),
    'selector-complexity': options('selector-complexity/none'),
    'use-baseline': options('use-baseline/newly'),
    'use-layers': options('use-layers/options'),
  };
  const names = fs.readdirSync(path.join(root, 'tests/rules/css')).sort();
  const rules = Object.fromEntries(names.map(name => [`css/${name}`, ['error', ...(tolerant ? [] : others[name] ?? [])]]));
  return `import css from ${JSON.stringify(pathToFileURL(path.join(deps, '@eslint/css/dist/index.js')).href)};
export default [{ files: ['**/*.css'], plugins: { css }, language: 'css/css', languageOptions: { tolerant: ${tolerant} }, rules: ${JSON.stringify(rules)} }];
`;
}

// The part of ESLint: `lint DIRECTORY NUMBER COUNT` writes what it says of one of every COUNT files.
if (process.argv[2] === 'lint') {
  const [, , , dir, number, count] = process.argv;
  const require = createRequire(path.join(deps, 'x.js'));
  const { Linter } = require('eslint');
  const { FlatConfigArray } = require(path.join(deps, 'eslint/lib/config/flat-config-array.js'));
  const { default: config } = await import(pathToFileURL(path.join(dir, 'eslint.config.mjs')).href);
  const configs = new FlatConfigArray(config, { basePath: dir });
  configs.normalizeSync();
  const linter = new Linter({ cwd: dir, configType: 'flat' });
  const files = fs.readdirSync(dir, { recursive: true }).filter(file => file.endsWith('.css')).sort();
  const results = [];
  const crashed = {};
  for (let i = Number(number); i < files.length; i += Number(count)) {
    const file = path.join(dir, files[i]);
    try {
      results.push({ filePath: file, messages: linter.verify(fs.readFileSync(file, 'utf8'), configs, { filename: file }) });
    } catch (error) {
      crashed[files[i]] = error.message.split('\n')[0];
    }
  }
  fs.writeFileSync(path.join(dir, `eslint.${number}.json`), JSON.stringify(results));
  fs.writeFileSync(path.join(dir, `crashed.${number}.json`), JSON.stringify(crashed));
  process.exit();
}

const byFile = lines => {
  const files = new Map();
  for (const line of lines.split('\n')) {
    if (line === '') continue;
    const file = line.slice(0, line.indexOf(':'));
    if (!files.has(file)) files.set(file, []);
    files.get(file).push(line);
  }
  return files;
};

const veslint = path.resolve(process.argv[2]);
const texts = JSON.parse(fs.readFileSync(process.argv[3], 'utf8'));
const work = fs.mkdtempSync(path.join(fs.realpathSync(os.tmpdir()), 'css-compare-'));
let failed = false;
for (const [set, tolerant] of Object.entries(sets)) {
  const dir = path.join(work, set);
  texts.forEach((text, i) => {
    const folder = path.join(dir, String(Math.floor(i / 1000)).padStart(3, '0'));
    if (i % 1000 === 0) fs.mkdirSync(folder, { recursive: true });
    fs.writeFileSync(path.join(folder, `${String(i).padStart(6, '0')}.css`), text);
  });
  fs.writeFileSync(path.join(dir, 'eslint.config.mjs'), configuration(tolerant));
  const count = os.availableParallelism();
  const started = Date.now();
  await Promise.all(Array.from({ length: count }, (_, number) => new Promise((resolve, reject) => {
    const child = spawn(process.execPath, [fileURLToPath(import.meta.url), 'lint', dir, String(number), String(count)], { stdio: 'inherit' });
    child.on('exit', code => (code === 0 ? resolve() : reject(new Error(`ESLint: exit ${code}`))));
  })));
  const eslintTime = Date.now() - started;
  const read = (name, number) => JSON.parse(fs.readFileSync(path.join(dir, `${name}.${number}.json`), 'utf8'));
  const results = Array.from({ length: count }, (_, number) => read('eslint', number)).flat();
  const crashed = Object.assign({}, ...Array.from({ length: count }, (_, number) => read('crashed', number)));
  const maxBuffer = 1 << 30;
  const theirs = byFile(execFileSync('python3', [path.join(root, 'tests/eslint_lines.py'), 'fixes'], { cwd: dir, input: JSON.stringify(results), encoding: 'utf8', maxBuffer }));
  const before = Date.now();
  const run = spawnSync(veslint, ['--fixes', '.'], { cwd: dir, encoding: 'utf8', maxBuffer, env: { ...process.env, VESLINT_CONFIG_CACHE: '0', VESLINT_ESLINT_DIR: path.dirname(deps) } });
  const veslintTime = Date.now() - before;
  if (run.status > 1 || run.status === null) throw new Error(`veslint: exit ${run.status}: ${run.stderr.slice(0, 2000)}`);
  const ours = byFile(run.stdout);
  let lines = 0;
  const different = [];
  for (const file of new Set([...theirs.keys(), ...ours.keys()])) {
    if (file in crashed) continue;
    const [a, b] = [theirs.get(file) ?? [], ours.get(file) ?? []];
    lines += a.length;
    if (a.length !== b.length || a.some((line, i) => line !== b[i])) different.push([file, a, b]);
  }
  different.sort(([a], [b]) => fs.statSync(path.join(dir, a)).size - fs.statSync(path.join(dir, b)).size);
  for (const [file, a, b] of different.slice(0, 25)) {
    console.log(`${set} ${file}: ${JSON.stringify(fs.readFileSync(path.join(dir, file), 'utf8').slice(0, 300))}`);
    const at = a.findIndex((line, i) => line !== b[i]);
    const first = at < 0 ? a.length : at;
    console.log(`  ESLint  ${(a[first] ?? '(nothing)').slice(0, 500)}`);
    console.log(`  veslint ${(b[first] ?? '(nothing)').slice(0, 500)}`);
  }
  const reasons = {};
  for (const reason of Object.values(crashed)) reasons[reason] = (reasons[reason] ?? 0) + 1;
  console.log(`${different.length === 0 ? 'ok    ' : 'FAIL  '} ${set}: ${texts.length} stylesheets, ${lines} problems, ${different.length} different; ESLint crashes on ${Object.keys(crashed).length}: ${JSON.stringify(reasons)}; ESLint ${eslintTime} ms in ${count} processes, veslint ${veslintTime} ms with the resolution of the configuration`);
  if (different.length > 0) failed = true;
}
fs.rmSync(work, { recursive: true });
process.exitCode = failed ? 1 : 0;
