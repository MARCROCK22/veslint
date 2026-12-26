// compare.mjs VESLINT TEXTS [SET [K/N]]: what every rule of @eslint/css and the ones of other plugins that run on
// .css files say of many stylesheets, with ESLint 10.17.0 and with veslint: the problems, their order,
// positions, fixes and suggestions. TEXTS is a JSON list of stylesheets (`TEXTS=<file> node
// tools/css_diff.mjs`: the published ones of build/upstream/css-corpus, css-tree's fixtures, the cases of
// the rules, and pieces of them mixed). Each is linted with the default options and `tolerant`, and with
// other options without it; and one of every four of them and the ones of tailwind.mjs with the two
// customSyntax of tailwind-csstree, with and without `tolerant` (SET, the name of one of `sets`: only it;
// K/N: only the K-th of every N stylesheets).
// The ones some rule crashes on in ESLint are left out. It is not part of `make test`: it needs build/upstream/css-deps,
// build/upstream/plugins-new, build/eval and bun.
import { execFileSync, spawn, spawnSync } from 'node:child_process';
import fs from 'node:fs';
import { createRequire, registerHooks } from 'node:module';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { tailwindTexts } from './tailwind.mjs';

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(here, '../..');
const deps = path.join(root, 'build/upstream/css-deps/node_modules');
const evaluated = path.join(root, 'build/eval/spider-byte/node_modules');
const sets = {
  tolerant: { tolerant: true },
  strict: { tolerant: false },
  tailwind4: { tolerant: false, syntax: 'tailwind4' },
  'tailwind4-tolerant': { tolerant: true, syntax: 'tailwind4' },
  tailwind3: { tolerant: false, syntax: 'tailwind3' },
  'tailwind3-tolerant': { tolerant: true, syntax: 'tailwind3' },
};

function configuration({ tolerant, syntax }) {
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
  // The ones of other plugins, with other options than the default ones when the parser is strict.
  const comments = '@eslint-community/eslint-comments';
  Object.assign(rules, Object.fromEntries(['disable-enable-pair', 'no-aggregating-enable', 'no-duplicate-disable', 'no-restricted-disable', 'no-unlimited-disable', 'no-unused-enable', 'no-use', 'require-description'].map(name => [`${comments}/${name}`, 'error'])));
  Object.assign(rules, {
    '@stylistic/eol-last': 'error',
    '@stylistic/linebreak-style': ['error', tolerant ? 'unix' : 'windows'],
    '@stylistic/no-trailing-spaces': ['error', tolerant ? {} : { skipBlankLines: true, ignoreComments: true }],
    'no-restricted-syntax': ['error', ...(tolerant ? ['Raw', 'Atrule > AtrulePrelude'] : ['Function[name="url"]', 'Declaration[important=true]:exit', 'Rule:has(NestingSelector)', 'Selector > :first-child'])],
  });
  if (syntax) {
    // Their nodes, whose children ESLint's traversal does not enter.
    rules['no-restricted-syntax'] = ['error', 'TailwindThemeKey', 'TailwindUtilityClass[variant]', 'TailwindUtilityClass[name.name=/x|p-/]', 'TailwindUtilityClass[variant.name="hover"]:exit', 'TailwindThemeKey[children.0.name="spacing"]', 'AtrulePrelude > Identifier', 'TailwindUtilityClass > Identifier', 'Function[name="theme"] *'];
  }
  const unicorn = {
    'unicorn/indent': [{ indent: 2 }],
    'unicorn/string-content': [{ patterns: { a: 'b', '\\s+': { suggest: ' ', fix: false } } }],
    'unicorn/prefer-named-character-references': [{ checkStrings: true }],
    'unicorn/relative-url-style': ['always'],
    'unicorn/id-match': ['^[a-z]+(-[a-z]+)*$'],
    'unicorn/filename-case': [{ case: 'camelCase' }],
    'unicorn/escape-case': ['lowercase'],
    'unicorn/single-line-block-comment-style': ['single-line'],
    'unicorn/number-literal-case': [{ hexadecimalValue: 'lowercase' }],
    'unicorn/name-replacements': [{ replacements: { a: { b: true } } }],
    'unicorn/comment-content': [{ checkUniformCase: false }],
  };
  const plugin = file => JSON.stringify(pathToFileURL(file).href);
  return `import { createRequire } from 'node:module';
import css from ${plugin(path.join(deps, '@eslint/css/dist/index.js'))};
import stylistic from ${plugin(path.join(evaluated, '@stylistic/eslint-plugin/dist/index.js'))};
import unicorn from ${plugin(path.join(evaluated, 'eslint-plugin-unicorn/dist/index.js'))};
${syntax ? `import { ${syntax} } from ${plugin(path.join(deps, 'tailwind-csstree/dist/index.js'))};` : ''}
const comments = createRequire(import.meta.url)(${JSON.stringify(path.join(root, 'build/upstream/plugins-new/node_modules/@eslint-community/eslint-plugin-eslint-comments'))});
const options = ${JSON.stringify(tolerant ? {} : unicorn)};
const rules = ${JSON.stringify(rules)};
for (const [name, { meta }] of Object.entries(unicorn.rules)) {
  if (['*', 'css/css'].some(language => meta.languages?.includes(language))) rules['unicorn/' + name] = ['error', ...(options['unicorn/' + name] ?? [])];
}
export default [{ files: ['**/*.css'], plugins: { css, '@stylistic': stylistic, ${JSON.stringify(comments)}: comments, unicorn }, language: 'css/css', languageOptions: { tolerant: ${tolerant}${syntax ? `, customSyntax: ${syntax}` : ''} }, rules }];
`;
}

// The part of ESLint: `lint DIRECTORY NUMBER COUNT` writes what it says of one of every COUNT files.
if (process.argv[2] === 'lint') {
  const [, , , dir, number, count] = process.argv;
  const require = createRequire(path.join(deps, 'x.js'));
  // @eslint/css makes the css-tree of a customSyntax again for each file, which takes most of the time. It
  // is made once here (FRESH=1: as there), and used for every file, as the one without a customSyntax is.
  if (!process.env.FRESH) {
    registerHooks({
      load(url, context, nextLoad) {
        const loaded = nextLoad(url, context);
        if (!url.endsWith('/@eslint/css-tree/lib/index.js')) return loaded;
        const source = Buffer.from(loaded.source).toString();
        const kept = source.replace(/,\s*fork\s*\} = syntax;/, '} = syntax;\nconst forks = new WeakMap();\nexport const fork = given => forks.get(given) ?? forks.set(given, syntax.fork(given)).get(given);');
        if (kept === source) throw new Error('css-tree does not export `fork` as it did');
        return { ...loaded, source: kept };
      },
    });
  }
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
const allTexts = JSON.parse(fs.readFileSync(process.argv[3], 'utf8'));
const [part, parts] = (process.argv[5] ?? '1/1').split('/').map(Number);
const work = fs.mkdtempSync(path.join(fs.realpathSync(os.tmpdir()), 'css-compare-'));
let failed = false;
for (const [set, given] of Object.entries(sets)) {
  if (process.argv[4] !== undefined && process.argv[4] !== set) continue;
  const dir = path.join(work, set);
  const texts = (given.syntax ? [...tailwindTexts(4000), ...allTexts.filter((_, i) => i % 4 === 0)] : allTexts).filter((_, i) => i % parts === part - 1);
  texts.forEach((text, i) => {
    const folder = path.join(dir, String(Math.floor(i / 1000)).padStart(3, '0'));
    if (i % 1000 === 0) fs.mkdirSync(folder, { recursive: true });
    fs.writeFileSync(path.join(folder, `${String(i).padStart(6, '0')}.css`), text);
  });
  fs.writeFileSync(path.join(dir, 'eslint.config.mjs'), configuration(given));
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
