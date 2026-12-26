// tools/gen_other_resolver_cases.mjs MODULES [SEED [TREES [COUNT]]] > tests/other_resolver_cases.json:
// random trees of packages and what the other published resolvers of eslint-plugin-import that veslint
// has (importx/other_resolvers.v) find in them, asked by eslint-plugin-import-x 4.20.4 (of
// build/upstream/import-x), with random options. MODULES is a directory with node_modules where they are:
//   npm install --prefix MODULES --legacy-peer-deps eslint-import-resolver-alias@1.1.2 \
//     eslint-import-resolver-alias-array@1.2.2 eslint-import-resolver-custom-alias@1.3.2 \
//     eslint-import-resolver-jest@3.0.2 eslint-import-resolver-vite@2.2.0 \
//     eslint-import-resolver-meteor@0.4.0 eslint-import-resolver-reactnative@1.0.2 \
//     eslint-import-resolver-react-native@0.2.0 eslint-import-resolver-nuxt@1.0.1 \
//     eslint-import-resolver-jsconfig@1.1.0 eslint-import-resolver-module-alias@0.1.0 \
//     eslint-import-resolver-babel-plugin-root-import@1.1.1 babel-plugin-root-import@5.1.0 \
//     eslint-import-resolver-exports@1.0.0-beta.5 eslint-plugin-import-exports-imports-resolver@1.0.1 \
//     @tophat/eslint-import-resolver-require@1.0.0 eslint-import-resolver-oxc@0.15.0 oxc-resolver@11
// Paths are relative to the root of their tree. The committed file is the one of the default arguments.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { createRequire, Module } from 'node:module';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { below, conditions, makeRequest, makeTree, maybe, pick, random, seed, some, writeTree } from './resolver_trees.mjs';

const script = fileURLToPath(import.meta.url);
const plugin = path.join(path.dirname(script), '..', 'build/upstream/import-x/node_modules');
const [modules, seedText = '1', treesText = '10', countText = '340'] = process.argv.slice(2);

const extensionLists = [['.js'], ['.ts', '.js'], ['.js', '.ts', '.tsx', '.json'], ['.d.ts', '.mjs'], []];
const withExtensions = p => (maybe(p) ? { extensions: pick(extensionLists) } : {});
const targets = ['./app', './lib', 'lib', '<root>/app', './app/lib', '.', 'one', '@s/one', './missing', '../lib', 'app/a'];
const aliasNames = ['@', '~', 'x', 'lib', 'one', '@s/one', '@app', '#', '.*', 'x/y', '(x|~)', 'l.b', ''];
const maps = arrays => Array.from({ length: below(4) }, () => [pick(aliasNames), arrays && maybe(0.4) ? some(targets, 0.3) : pick(targets)]);
const aliasObject = () => Object.fromEntries(maps(false));
const oldOptions = () => ({
  ...withExtensions(0.5),
  ...(maybe(0.2) ? { moduleDirectory: pick([['node_modules', 'vendor'], 'vendor', ['lib']]) } : {}),
  ...(maybe(0.2) ? { paths: pick([['lib'], ['<root>/app', 'node_modules'], '<root>/vendor']) } : {}),
  ...(maybe(0.2) ? { preserveSymlinks: maybe(0.7) } : {}),
});

// The options of each resolver, and requests of its own.
const kinds = {
  'eslint-import-resolver-alias': {
    options: () => (maybe(0.3) ? maps(false) : maybe(0.1) ? true : { ...(maybe(0.9) ? { map: maps(false) } : {}), ...withExtensions(0.6) }),
  },
  'eslint-import-resolver-alias-array': {
    options: () => (maybe(0.3) ? maps(true) : { map: maps(true), ...withExtensions(0.6) }),
  },
  'eslint-import-resolver-custom-alias': {
    options: () => (maybe(0.05) ? true : {
      ...(maybe(0.9) ? { alias: aliasObject() } : {}), ...withExtensions(0.6),
      ...(maybe(0.4) ? { packages: some(['*', 'app/*', './node_modules/@s/*', 'missing/*', '{app,lib}/*', 'node_modules/{one,two}', '<root>/*'], 0.4) } : {}),
    }),
  },
  'eslint-import-resolver-jest': {
    options: () => (maybe(0.3) ? {} : maybe(0.05) ? true : { jestConfigFile: pick(['jest.config.json', './jest.config.json', '<root>/jest.config.json', 'missing.json']) }),
  },
  'eslint-import-resolver-vite': {
    options: () => (maybe(0.05) ? pick([true, {}]) : { viteConfig: {
      ...(maybe(0.2) ? { root: pick(['app', '<root>/lib', '.']) } : {}),
      ...(maybe(0.3) ? { publicDir: pick([false, 'lib', '<root>/app', 'app']) } : {}),
      ...(maybe(0.9) ? { resolve: {
        ...(maybe(0.9) ? { alias: maybe(0.05) ? 'x' : maybe(0.5) ? aliasObject() : maps(false).map(([find, replacement]) => ({ find, replacement })) } : {}),
        ...withExtensions(0.4),
      } } : {}),
    } }),
  },
  'eslint-import-resolver-meteor': {
    options: () => (maybe(0.4) ? true : { ...oldOptions(), ...(maybe(0.2) ? { meteorDir: pick(['app', 'missing']) } : {}) }),
    requests: () => pick(['meteor/one', 'meteor/s:two', 'meteor/tw', 'meteor/x:y', 'meteor/one/a', '/app/a', '/lib/a', '/client/a', './server/a', '../server/a', '../client/a', './client/a']),
  },
  'eslint-import-resolver-reactnative': {
    options: () => (maybe(0.5) ? true : oldOptions()),
    requests: () => pick(['root/', 'app/', 'other/']) + pick(['a', 'lib/a', 'app/a', 'native', 'lib', 'index']),
  },
  'eslint-import-resolver-react-native': {
    options: () => (maybe(0.3) ? true : { ...oldOptions(), ...(maybe(0.7) ? { platform: pick(['both', 'any', 'ios', 'android']) } : {}) }),
    requests: () => pick(['./', '../', './lib/', './app/']) + pick(['native', 'both', 'ios', 'p.png', 'q.png', 'r.jpg', 'screens', 's.gif']),
  },
  'eslint-import-resolver-nuxt': {
    options: () => (maybe(0.4) ? true : { ...oldOptions(), ...(maybe(0.3) ? { rootDir: pick(['app', '<root>/app', '.']) } : {}), ...(maybe(0.3) ? { nuxtSrcDir: pick(['lib', 'app', './lib']) } : {}) }),
    requests: () => pick(['~/a', '~~/app/a', '@/lib/a', '@@/a', '@@/', '~store', '@store', '@router', 'x!./a', './a?x', '~~', '~', '@/', 'one/@/a', '~lib/a', 'raw!~/lib/a']),
  },
  'eslint-import-resolver-jsconfig': {
    options: () => (maybe(0.05) ? true : {
      ...(maybe(0.95) ? { config: maybe(0.5) ? pick(['jsconfig.json', '<root>/jsconfig.json', './app/jsconfig.json', 'missing.json']) : { ...(maybe(0.95) ? { compilerOptions: maybe(0.9) ? { paths: Object.fromEntries(maps(false).map(([name, to]) => [name + pick(['', '/*']), [to + pick(['', '/*'])]])) } : {} } : {}) } } : {}),
      ...withExtensions(0.5),
      ...(maybe(0.3) ? { packages: some(['*', 'app/*', 'node_modules/@s/*', ...(maybe(0.1) ? ['missing/*'] : [])], 0.5) } : {}),
    }),
  },
  'eslint-import-resolver-module-alias': {
    options: () => ({ base: pick(['.', '<root>', 'app', './app', 'missing']), ...withExtensions(0.5) }),
  },
  'eslint-import-resolver-babel-plugin-root-import': {
    options: () => (maybe(0.4) ? true : maybe(0.4) ? Array.from({ length: below(3) }, rootImport) : rootImport()),
    requests: () => pick(['~/', '~', '@/', '/', '~/lib/', '@', '~/app/']) + pick(['a', 'index', 'lib', 'a.js', '']),
  },
  'eslint-import-resolver-exports': {
    options: () => (maybe(0.4) ? true : { ...(maybe(0.6) ? { conditions: some(conditions, 0.4) } : {}), ...(maybe(0.4) ? { require: true } : {}), ...(maybe(0.3) ? { browser: true } : {}), ...(maybe(0.3) ? { unsafe: true } : {}) }),
  },
  'eslint-plugin-import-exports-imports-resolver': {
    options: () => (maybe(0.5) ? true : { alias: Object.fromEntries(maps(false).map(([name, to]) => [name || 'x', maybe(0.5) ? to : { alias: to, fromModuleDirectory: pick(['app', 'lib', 'missing']) }])) }),
  },
  '@tophat/eslint-import-resolver-require': { options: () => true },
  'eslint-import-resolver-oxc': {
    options: () => (maybe(0.4) ? true : {
      ...withExtensions(0.3),
      ...(maybe(0.2) ? { conditionNames: some(conditions, 0.5) } : {}),
      ...(maybe(0.2) ? { mainFields: ['main', 'module'] } : {}),
      ...(maybe(0.3) ? { alias: Object.fromEntries(maps(false).filter(([name]) => name && !/[(*.]/.test(name)).map(([name, to]) => [name, [to]])) } : {}),
      ...(maybe(0.2) ? { tsconfig: { configFile: '<root>/app/tsconfig.json', references: 'auto' } } : {}),
      ...(maybe(0.1) ? { symlinks: false } : {}),
      ...(maybe(0.1) ? { roots: ['<root>/app'] } : {}),
    }),
  },
};
const rootImport = () => ({ ...(maybe(0.6) ? { rootPathPrefix: pick(['~', '@', '/', '#', '@@']) } : {}), ...(maybe(0.7) ? { rootPathSuffix: pick(['app', './lib', '/lib/', 'app/lib', '']) } : {}) });
const aliasRequest = () => pick(['@/', '~/', 'x/', 'lib/', 'one/', '@s/one/', '@app/', '#/', 'x/y/', '', 'xx/', 'x']) + pick(['a', 'b', 'index', 'lib', 'a.js', 'lib/a', 'app/a', '', 'foo.bar', 'main']);

// What the configurations of those resolvers name.
const addFiles = tree => {
  const put = (name, text = '') => {
    for (const key of Object.keys(tree.files)) if (key.startsWith(name + '/') || name.startsWith(key + '/')) return;
    tree.files[name] = text;
  };
  const change = (name, values) => {
    try {
      const value = JSON.parse(tree.files[name]);
      if (!Array.isArray(value)) tree.files[name] = JSON.stringify({ ...value, ...values });
    } catch {}
  };
  // Node.js loads no resolver from a directory whose package.json is JSON but no object.
  for (const name of Object.keys(tree.files)) {
    if (!/(?:^|\/)package\.json$/.test(name)) continue;
    let value = {};
    try {
      value = JSON.parse(tree.files[name]);
    } catch {}
    if (Array.isArray(value) || value === null || typeof value !== 'object') tree.files[name] = '{}';
  }
  const jest = () => ({
    ...(maybe(0.4) ? { rootDir: pick(['app', '<root>', '<root>/lib', '.']) } : {}),
    ...(maybe(0.8) ? { moduleNameMapper: Object.fromEntries(some([['^@/(.*)$', '<rootDir>/$1'], ['^~/(.*)$', '<rootDir>/app/$1'], ['\\.css$', 'one'], ['^(x)/(.*)$', '<rootDir>/$2/$1'], ['^lib', '$&$$'], ['^one$', '@s/one'], ['one', '<rootDir>/lib/a.js'], ...(maybe(0.1) ? [['(', 'x']] : [])], 0.5)) } : {}),
    ...(maybe(0.3) ? { modulePaths: pick([['<rootDir>'], ['<rootDir>/lib', 'app'], ['<root>/vendor']]) } : {}),
    ...(maybe(0.3) ? { moduleDirectories: pick([['node_modules', 'lib'], ['vendor']]) } : {}),
    ...(maybe(0.5) ? { moduleFileExtensions: pick([['ts', 'js'], ['js', 'json'], ['d.ts', 'mjs', 'js']]) } : {}),
  });
  const aliases = () => Object.fromEntries(maps(false).map(([name, to]) => [name, to.replace('<root>', '.')]));
  const babel = () => ({ plugins: some(['x', ['y', {}], pick(['babel-plugin-root-import', ['root-import', rootImport()], ['babel-plugin-root-import', [rootImport(), rootImport()]], ['babel-plugin-root-import']])], 0.8) });
  if (maybe(0.8)) change('package.json', { ...(maybe(0.7) ? { jest: jest() } : {}), ...(maybe(0.8) ? { _moduleAliases: aliases() } : {}), ...(maybe(0.4) ? { babel: babel() } : {}) });
  if (maybe(0.8)) change('app/package.json', { ...(maybe(0.7) ? { jest: jest() } : {}), ...(maybe(0.8) ? { _moduleAliases: aliases() } : {}) });
  for (const name of ['jest.config.json', 'app/jest.config.json']) if (maybe(0.7)) put(name, JSON.stringify(jest()));
  if (maybe(0.5)) put('.babelrc', JSON.stringify(babel()) + (maybe(0.3) ? ' // end' : ''));
  for (const name of ['jsconfig.json', 'app/jsconfig.json']) if (maybe(0.8)) put(name, JSON.stringify({ compilerOptions: { paths: Object.fromEntries(maps(false).map(([key, to]) => [key + '/*', [to.replace('<root>', '.') + '/*']])) } }));
  put(pick(['.meteor/versions', 'app/.meteor/versions']), 'one@1.2.3\ntwo@1.0.0 # x\ns:two@1.0.0\n');
  put(pick(['.meteor/packages', 'app/.meteor/packages']), 'one\ns:two@1.0.0   # x\nx:yz\n');
  for (const name of ['client/a.js', 'server/a.js', 'client/server/a.js', 'a.native.js', 'lib/both.ios.js', 'lib/both.android.js', 'app/ios.ios.js', 'native.ios.js', 'app/screens/index.ios.js', 'app/screens/index.android.js', 'lib/p@2x.png', 'lib/q.ios.png', 'lib/q@3x.android.png', 'app/r@1.5x.ios.jpg', 'app/s.gif', 'store/index.js', 'one.jsnext/package.json']) if (maybe(0.7)) put(name);
  for (const name of ['one', 'two', '@s/one']) if (maybe(0.3)) change(`node_modules/${name}/package.json`, { 'jsnext:main': pick(['./a.js', 'lib', 'missing', 'index']) });
  if ('one.jsnext/package.json' in tree.files) tree.files['one.jsnext/package.json'] = '{"jsnext:main":"../a"}';
};

if (process.env.OTHER_TREE) {
  // A process for each tree and resolver: they keep what they read.
  const { sets, requests, dir } = JSON.parse(fs.readFileSync(process.env.OTHER_TREE, 'utf8'));
  const load = file => import(pathToFileURL(path.join(plugin, 'eslint-plugin-import-x/lib', file)).href);
  const { resolve } = await load('utils/resolve.js');
  const { importType } = await load('utils/import-type.js');
  const real = sets.map(set => JSON.parse(JSON.stringify(set).replaceAll('<root>', dir)));
  const out = requests.map(([set, from, request]) => {
    const file = path.join(dir, from);
    const errors = [];
    const context = { physicalFilename: file, filename: file, cwd: dir, settings: real[set], report: ({ message }) => errors.push(message.split('\n')[0]) };
    const name = request.replaceAll('<root>', dir);
    process.chdir(dir);
    // Module._findPath remembers what it found with other extensions.
    for (const key of Object.keys(Module._pathCache)) delete Module._pathCache[key];
    const found = resolve(name, context);
    process.chdir(dir);
    const kind = importType(name, context);
    const place = text => text.replaceAll(dir, '<root>');
    return [set, from, request, errors.length > 0 ? place(errors[0]) : found === undefined ? 'nothing' : found === null ? 'builtin' : './' + path.relative(dir, found), kind];
  });
  fs.writeFileSync(process.env.OTHER_TREE, JSON.stringify(out));
  process.exit(0);
}

seed(seedText);
const base = fs.realpathSync(fs.mkdtempSync(path.join(process.env.WORK_DIR ?? os.tmpdir(), 'resolvers-')));
const from = createRequire(path.join(path.resolve(modules), 'x.js'));
const names = Object.keys(kinds);
const out = [];
try {
  for (let i = 0; i < Number(treesText); i++) {
    const tree = makeTree();
    addFiles(tree);
    // The packages of the resolvers: the plugin loads the real ones, and veslint looks at the name.
    for (const name of names) {
      const main = path.join(path.resolve(modules), 'node_modules', name);
      const manifest = JSON.parse(fs.readFileSync(path.join(main, 'package.json'), 'utf8'));
      tree.files[`node_modules/${name}/package.json`] = JSON.stringify({ name, main: 'index.js' });
      tree.files[`node_modules/${name}/index.js`] = `module.exports = require(${JSON.stringify(from.resolve(name))}); // ${manifest.version}`;
    }
    tree.files['node_modules/eslint-plugin-import-x/package.json'] = '{"name":"eslint-plugin-import-x"}';
    const dir = path.join(base, String(i));
    // The configurations name the root of the tree, which has another place in the test.
    const placed = { ...tree, files: Object.fromEntries(Object.entries(tree.files).map(([name, text]) => [name, text.replaceAll('<root>', dir)])) };
    writeTree(placed, dir);
    tree.links = placed.links;
    const file = path.join(base, 'tree.json');
    const settings = [];
    const cases = [];
    for (const name of names) {
      const sets = Array.from({ length: 2 }, () => ({ 'import-x/resolver': { [name]: kinds[name].options() } }));
      const requests = Array.from({ length: Math.ceil(Number(countText) / names.length) }, () => {
        const file = pick(['a.ts', 'a.ts', 'app/a.ts', 'app/b.ts', 'app/lib/a.ts', 'lib/a.js', 'node_modules/one/a.js', 'client/x.ts', 'server/x.ts']);
        const at = path.posix.dirname(file) === '.' ? '' : path.posix.dirname(file);
        const r = random();
        return [below(sets.length), file, r < 0.45 && kinds[name].requests ? kinds[name].requests() : r < 0.45 ? aliasRequest() : makeRequest(tree, at)];
      });
      fs.writeFileSync(file, JSON.stringify({ sets, requests, dir }));
      const run = spawnSync(process.execPath, [script], { cwd: dir, env: { ...process.env, OTHER_TREE: file }, stdio: ['ignore', 'ignore', 'pipe'], encoding: 'utf8' });
      if (run.status !== 0) throw new Error(name + ': ' + run.stderr);
      cases.push(...JSON.parse(fs.readFileSync(file, 'utf8')).map(([set, ...rest]) => [settings.length + set, ...rest]));
      settings.push(...sets);
    }
    for (const key of Object.keys(tree.files)) {
      if (key.endsWith('/index.js') && names.some(name => key === `node_modules/${name}/index.js`)) tree.files[key] = '';
    }
    out.push({ ...tree, categories: {}, settings, cases });
  }
} finally {
  fs.rmSync(base, { recursive: true, force: true });
}
console.log('[\n' + out.map(tree => JSON.stringify(tree)).join(',\n') + '\n]');
