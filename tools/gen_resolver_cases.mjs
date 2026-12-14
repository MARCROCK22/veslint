// tools/gen_resolver_cases.mjs [SEED [TREES [COUNT]]] > tests/resolver_cases.json: random trees of packages
// and the files unrs-resolver 1.13.0 (of build/upstream/import-x) finds in them for random requests
// with random options, for importx/resolver_test.v. Paths are relative to the root of their tree.
// The committed file is the one of no arguments.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';
import { below, conditions, makeRequest, makeTree, maybe, pick, random, seed, some, writeTree } from './resolver_trees.mjs';

const root = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const { ResolverFactory } = createRequire(path.join(root, 'build/upstream/import-x/package.json'))('unrs-resolver');
const [seedText = '1', treesText = '12', countText = '60'] = process.argv.slice(2);
seed(seedText);

const makeOptions = tree => {
  const r = random();
  let out = {};
  if (r < 0.25) out = { extensions: ['.mjs', '.cjs', '.js', '.json', '.node'], conditionNames: ['import', 'require', 'default'], mainFields: ['module', 'main'], builtinModules: true, symlinks: false };
  else if (r < 0.6) {
    out = {
      conditionNames: ['types', 'import', 'esm2020', 'es2020', 'es2015', 'require', 'node', 'node-addons', 'browser', 'default'],
      extensions: ['.ts', '.tsx', '.d.ts', '.js', '.jsx', '.json', '.node'],
      extensionAlias: {
        '.js': ['.ts', '.tsx', '.d.ts', '.js'], '.ts': ['.ts', '.d.ts', '.js'], '.jsx': ['.tsx', '.d.ts', '.jsx'],
        '.tsx': ['.tsx', '.d.ts', '.jsx', '.js'], '.cjs': ['.cts', '.d.cts', '.cjs'], '.mjs': ['.mts', '.d.mts', '.mjs'], '.mts': ['.mts', '.d.mts', '.mjs'],
      },
      mainFields: ['types', 'typings', 'module', 'main'],
    };
    if (maybe(0.7)) out.tsconfig = { configFile: pick(['tsconfig.json', 'tsconfig.json', 'app/tsconfig.json', 'app', ...(maybe(0.2) ? ['missing.json'] : [])]), ...(maybe(0.8) ? { references: 'auto' } : {}) };
  } else {
    if (maybe(0.7)) out.extensions = some(['.ts', '.js', '.json', '.d.ts', '.mjs', '.tsx', ''], 0.5);
    if (maybe(0.6)) out.conditionNames = some(conditions, 0.5);
    if (maybe(0.5)) out.mainFields = some(['module', 'main', 'types', 'browser'], 0.6);
    if (maybe(0.3)) out.tsconfig = { configFile: 'tsconfig.json', references: 'auto' };
  }
  if (maybe(0.15)) out.aliasFields = pick([['browser'], [['browser']]]);
  if (maybe(0.15)) out.mainFiles = pick([['index'], ['main', 'index'], []]);
  if (maybe(0.12)) out.modules = pick([['node_modules', 'vendor'], ['vendor'], 'node_modules', ['lib']]);
  // One alias: the order of several is not defined.
  if (maybe(0.2)) out.alias = { [pick(['one', 'one$', '@', '@/*', 'x*', './a', 'two', 'lib*.js', 'lx*b'])]: Array.from({ length: 1 + below(2) }, () => pick(['two', './app', '<root>/app', '<root>/app/*', '<root>/lib/a.js', './lib/*', '@s/one', null])) };
  if (maybe(0.1)) out.fallback = { [pick(['missing', 'three', './zzz', '@/*'])]: [pick(['one', '<root>/app', './a', null])] };
  if (maybe(0.08)) out.preferRelative = true;
  if (maybe(0.05)) out.preferAbsolute = true;
  if (maybe(0.1)) out.roots = ['<root>/app', '<root>'];
  if (maybe(0.05)) out.fullySpecified = true;
  if (maybe(0.06)) out.enforceExtension = pick([0, 1, 2]);
  if (maybe(0.15)) out.symlinks = maybe(0.5);
  if (maybe(0.05)) out.allowPackageExportsInDirectoryResolve = true;
  if (maybe(0.02)) out.restrictions = [{ path: '<root>/app' }];
  return out;
};

const base = fs.realpathSync(fs.mkdtempSync(path.join(process.env.WORK_DIR ?? os.tmpdir(), 'resolver-')));
const out = [];
try {
  for (let i = 0; i < Number(treesText); i++) {
    const tree = makeTree();
    const dir = path.join(base, String(i));
    writeTree(tree, dir);
    const place = value => JSON.parse(JSON.stringify(value).replaceAll('<root>', dir));
    const cases = [];
    const sets = Array.from({ length: 1 + Math.floor(Number(countText) / 10) }, () => makeOptions(tree));
    const factories = sets.map(options => {
      const placed = place(options);
      if (placed.tsconfig) placed.tsconfig.configFile = path.join(dir, placed.tsconfig.configFile);
      return new ResolverFactory(placed);
    });
    const dirs = ['', '', 'app', 'app', 'app/lib', 'lib', 'node_modules/one', 'node_modules/linked', 'node_modules/@s/two', 'app/missing'];
    for (let n = 0; n < Number(countText); n++) {
      const set = below(sets.length);
      const from = pick(dirs);
      const request = makeRequest(tree, from);
      const result = factories[set].sync(path.join(dir, from), request.replaceAll('<root>', dir));
      const expected = result.path === undefined ? null : path.relative(dir, result.path).split(path.sep).join('/');
      cases.push(process.env.ERRORS ? [set, from, request, expected, result.error ?? null] : [set, from, request, expected]);
    }
    out.push({ ...tree, options: sets, cases });
  }
} finally {
  fs.rmSync(base, { recursive: true, force: true });
}
console.log('[\n' + out.map(tree => JSON.stringify(tree)).join(',\n') + '\n]');
