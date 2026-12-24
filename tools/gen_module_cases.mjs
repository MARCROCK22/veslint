// tools/gen_module_cases.mjs [SEED [TREES [COUNT]]] > tests/module_cases.json: random trees of packages
// and what eslint-plugin-import-x 4.20.4 (of build/upstream/import-x), with random settings, finds in
// them for random requests and takes the kind of the import for, for importx/resolver_test.v. Paths are
// relative to the root of their tree. The committed file is the one of no arguments.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { createRequire } from 'node:module';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { below, conditions, makeRequest, makeTree, maybe, pick, random, seed, some, writeTree } from './resolver_trees.mjs';

const script = fileURLToPath(import.meta.url);
const modules = path.join(path.dirname(script), '..', 'build/upstream/import-x/node_modules');
const [seedText = '1', treesText = '12', countText = '100'] = process.argv.slice(2);

const ranges = ['>=18', '^12.20', '>= 12.17 <13', '13.x', '^14.18 || >=16', '<12', '>=22', '13.1', '16.9', '*', 'x y'];

const addTsconfigs = tree => {
  const filesOf = () => ({
    ...(maybe(0.3) ? { files: some(['./a.ts', './app/a.ts', './index.ts', 'lib/a.ts', '../a.ts'], 0.5) } : {}),
    ...(maybe(0.5) ? { include: some(['app', 'lib', '**/*', './app/**/*.ts', '*.ts', 'src/*', '../lib', 'a?', '**/lib/*', 'l*', 'app/**', '${configDir}/app'], 0.3) } : {}),
    ...(maybe(0.4) ? { exclude: some(['app', 'lib', '**/a.ts', 'app/lib', '*.js', '**/src', './lib/*'], 0.3) } : {}),
  });
  for (const name of ['tsconfig.json', 'app/tsconfig.json', 'configs/base.json', 'configs/other.json', 'node_modules/cfg/tsconfig.json']) {
    const text = tree.files[name].replace(' // end', '');
    const value = { ...JSON.parse(text), ...filesOf() };
    if (maybe(0.4)) value.compilerOptions = { ...value.compilerOptions, ...(maybe(0.5) ? { allowJs: maybe(0.7) } : {}), ...(maybe(0.3) ? { outDir: pick(['./lib', 'app/lib', '${configDir}/lib']) } : {}), ...(maybe(0.2) ? { checkJs: true } : {}) };
    tree.files[name] = JSON.stringify(value);
  }
};

const addEngines = tree => {
  for (const name of ['package.json', 'app/package.json']) {
    if (!tree.files[name]?.startsWith('{"') || !maybe(0.7)) continue;
    try {
      tree.files[name] = JSON.stringify({ ...JSON.parse(tree.files[name]), engines: { node: pick(ranges) } });
    } catch {}
  }
};

const typescriptOptions = () => {
  const out = {};
  const r = random();
  if (r < 0.2) out.project = pick(['tsconfig.json', './app', 'app/tsconfig.json', '<root>/app', 'missing', '*.json', 'configs/*.json', 'app/**/tsconfig.json']);
  else if (r < 0.6) out.project = [['app', 'configs/other.json'], ['.', 'app'], ['./tsconfig.json', './app/tsconfig.json', './configs/base.json'], ['configs/{base,other}.json'], ['**/tsconfig.json'], ['app/*.json', 'tsconfig.json', '!**/app/package.json'], ['app', 'app', 'missing']][below(7)];
  else if (r < 0.75) out.tsconfig = { configFile: pick(['./app/tsconfig.json', 'tsconfig.json', 'missing.json', '<root>/configs/base.json']), ...(maybe(0.3) ? { references: 'auto' } : {}) };
  if (maybe(0.3)) out.alwaysTryTypes = maybe(0.5);
  if (maybe(0.1)) out.bun = true;
  if (maybe(0.2)) out.extensions = some(['.ts', '.js', '.d.ts', '.tsx', '.json'], 0.6);
  if (maybe(0.1)) out.conditionNames = some(conditions, 0.5);
  if (maybe(0.1)) out.mainFields = ['main'];
  if (maybe(0.1)) out.symlinks = false;
  if (Array.isArray(out.project)) out.noWarnOnMultipleProjects = true;
  return out;
};
const oldNodeOptions = () => {
  const out = {};
  if (maybe(0.5)) out.extensions = maybe(0.2) ? '.ts' : some(['.ts', '.js', '.d.ts', '.mjs', '.json'], 0.6);
  if (maybe(0.2)) out.moduleDirectory = pick([['node_modules', 'vendor'], 'vendor', ['lib']]);
  if (maybe(0.2)) out.paths = pick([['lib'], ['<root>/app', 'node_modules'], '<root>/vendor']);
  if (maybe(0.3)) out.preserveSymlinks = maybe(0.5);
  if (maybe(0.2)) out.includeCoreModules = maybe(0.5);
  if (maybe(0.1)) out.engines = pick([false, '>=18', '13.x']);
  if (maybe(0.1)) out.conditionNames = some(conditions, 0.5);
  return out;
};
const nodeOptions = () => {
  const out = {};
  if (maybe(0.5)) out.extensions = some(['.ts', '.js', '.d.ts', '.mjs', '.json'], 0.6);
  if (maybe(0.4)) out.conditionNames = some(conditions, 0.5);
  if (maybe(0.2)) out.mainFields = ['main', 'module'];
  if (maybe(0.2)) out.tsconfig = { configFile: pick(['<root>/tsconfig.json', '<root>/missing.json']), references: 'auto' };
  if (maybe(0.2)) out.modules = ['node_modules', 'vendor'];
  return out;
};

const makeSettings = () => {
  const out = {};
  const r = random();
  if (r < 0.15) ;
  else if (r < 0.3) out['import-x/resolver'] = { node: oldNodeOptions() };
  else if (r < 0.35) out['import-x/resolver'] = pick(['node', ['node'], 'typescript', { typescript: true }, 'nothing', { node: false, typescript: true }, 'eslint-import-resolver-node']);
  else if (r < 0.6) out['import-x/resolver'] = { typescript: typescriptOptions(), ...(maybe(0.3) ? { node: oldNodeOptions() } : {}) };
  else if (r < 0.65) out['import-x/resolve'] = oldNodeOptions();
  else {
    out['import-x/resolver-next'] = Array.from({ length: 1 + below(2) }, () => maybe(0.5)
      ? { interfaceVersion: 3, name: 'eslint-plugin-import-x:node', options: nodeOptions() }
      : { interfaceVersion: 3, name: 'eslint-import-resolver-typescript', options: typescriptOptions() });
    if (maybe(0.05)) out['import-x/resolver-next'].push(pick([{ name: 'mine' }, 'node']));
  }
  if (maybe(0.2)) out['import-x/core-modules'] = some(['one', 'x', 'two/a', '@s/one'], 0.5);
  if (maybe(0.2)) out['import-x/internal-regex'] = pick(['^@s/', '^one$', 'a$']);
  if (maybe(0.2)) out['import-x/external-module-folders'] = some(['node_modules', 'lib', 'app', '../lib', 'node_modules/one'], 0.5);
  return out;
};

// isProjects: the plugin keeps one resolver for each tsconfig of a list, whatever the other options are,
// so such settings need a process of their own.
const isProjects = set => JSON.stringify(set).includes('"project":');

if (process.env.MODULE_TREE) {
  // A process for each tree: the plugin keeps the tsconfig.json of the directory it starts in.
  const { tree, sets, requests, dir } = JSON.parse(fs.readFileSync(process.env.MODULE_TREE, 'utf8'));
  const load = file => import(pathToFileURL(path.join(modules, 'eslint-plugin-import-x/lib', file)).href);
  const { createNodeResolver } = await load('node-resolver.js');
  const { resolve } = await load('utils/resolve.js');
  const { importType } = await load('utils/import-type.js');
  const { createTypeScriptImportResolver } = await import(pathToFileURL(path.join(modules, 'eslint-import-resolver-typescript/lib/index.js')).href);
  const real = sets.map(set => {
    const settings = JSON.parse(JSON.stringify(set).replaceAll('<root>', dir));
    settings['import-x/resolver-next'] &&= settings['import-x/resolver-next'].map(item => item.options === undefined ? item
      : item.name.includes('typescript') ? createTypeScriptImportResolver(item.options) : createNodeResolver(item.options));
    return settings;
  });
  // With several projects, the resolver of the first one with the file counts once it has found a module
  // (veslint takes it from the start, not to depend on the order of the files).
  const warm = (from, settings) => {
    const file = path.join(dir, from);
    resolve(path.join(dir, 'tsconfig.json'), { physicalFilename: file, filename: file, cwd: dir, settings, report() {} });
  };
  for (const [set, from] of requests) {
    if (isProjects(sets[set])) warm(from, real[set]);
  }
  const out = requests.map(([set, from, request]) => {
    const file = path.join(dir, from);
    const errors = [];
    const context = { physicalFilename: file, filename: file, cwd: dir, settings: real[set], report: ({ message }) => errors.push(message.split('\n')[0]) };
    const name = request.replaceAll('<root>', dir);
    const found = resolve(name, context);
    const kind = importType(name, context);
    const place = text => text.replaceAll(dir, '<root>');
    return [set, from, request, errors.length > 0 ? place(errors[0]) : found === undefined ? 'nothing' : found === null ? 'builtin' : './' + path.relative(dir, found), kind];
  });
  fs.writeFileSync(process.env.MODULE_TREE, JSON.stringify(out));
  process.exit(0);
}

seed(seedText);
const base = fs.realpathSync(fs.mkdtempSync(path.join(process.env.WORK_DIR ?? os.tmpdir(), 'modules-')));
const { default: categoriesOf } = await import(pathToFileURL(path.join(modules, 'node-exports-info/getCategoriesForRange.js')).href);
const { default: mostRestrictive } = await import(pathToFileURL(path.join(modules, 'resolve/lib/select-most-restrictive.js')).href);
const categories = {};
for (const range of ranges) {
  try { categories[range] = mostRestrictive(categoriesOf(range)) ?? ''; } catch {}
}
const out = [];
try {
  for (let i = 0; i < Number(treesText); i++) {
    const tree = makeTree();
    addTsconfigs(tree);
    addEngines(tree);
    // The packages of the resolvers: the plugin loads its own, and veslint looks at the name.
    for (const name of ['eslint-import-resolver-node', 'eslint-import-resolver-typescript']) {
      const main = createRequire(path.join(modules, 'x.js')).resolve(name);
      tree.files[`node_modules/${name}/package.json`] = JSON.stringify({ name, main: 'index.js' });
      tree.files[`node_modules/${name}/index.js`] = `module.exports = require(${JSON.stringify(main)});`;
    }
    tree.files['node_modules/eslint-plugin-import-x/package.json'] = '{"name":"eslint-plugin-import-x"}';
    const dir = path.join(base, String(i));
    writeTree(tree, dir);
    const sets = Array.from({ length: 1 + Math.floor(Number(countText) / 20) }, makeSettings);
    const froms = ['a.ts', 'a.ts', 'app/a.ts', 'app/b.ts', 'app/lib/a.ts', 'lib/a.js', 'node_modules/one/a.js', 'node_modules/linked/a.ts', 'configs/a.ts', 'app/missing/a.ts'];
    const requests = Array.from({ length: Number(countText) }, () => {
      const from = pick(froms);
      return [below(sets.length), from, makeRequest(tree, path.posix.dirname(from) === '.' ? '' : path.posix.dirname(from))];
    });
    const file = path.join(base, 'tree.json');
    const cases = [];
    for (const group of [sets.map((set, i) => i).filter(i => !isProjects(sets[i])), ...sets.flatMap((set, i) => isProjects(set) ? [[i]] : [])]) {
      const own = requests.filter(([set]) => group.includes(set));
      if (own.length === 0) continue;
      fs.writeFileSync(file, JSON.stringify({ tree, sets, requests: own, dir }));
      const run = spawnSync(process.execPath, [script], { cwd: dir, env: { ...process.env, MODULE_TREE: file }, stdio: ['ignore', 'ignore', 'pipe'], encoding: 'utf8' });
      if (run.status !== 0) throw new Error(run.stderr);
      cases.push(...JSON.parse(fs.readFileSync(file, 'utf8')));
    }
    for (const key of Object.keys(tree.files)) {
      if (key.endsWith('/index.js') && key.includes('eslint-import-resolver-')) tree.files[key] = '';
    }
    out.push({ ...tree, categories, settings: sets, cases });
  }
} finally {
  fs.rmSync(base, { recursive: true, force: true });
}
console.log('[\n' + out.map(tree => JSON.stringify(tree)).join(',\n') + '\n]');
