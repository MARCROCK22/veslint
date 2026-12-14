// tools/resolver_trees.mjs: random trees of packages and random requests for gen_resolver_cases.mjs and
// gen_module_cases.mjs.
import fs from 'node:fs';
import path from 'node:path';

let state = 1;
export const seed = value => { state = Number(value) >>> 0; };
export const random = () => {
  state = (state + 0x6d2b79f5) >>> 0;
  let t = state;
  t = Math.imul(t ^ (t >>> 15), t | 1);
  t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
  return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
};
export const below = n => Math.floor(random() * n);
export const pick = list => list[below(list.length)];
export const maybe = p => random() < p;
export const some = (list, p) => list.filter(() => maybe(p));

const names = ['a', 'a', 'b', 'index', 'lib', 'foo.bar', 'main'];
const extensions = ['.js', '.js', '.js', '.ts', '.ts', '.tsx', '.json', '.mjs', '.cjs', '.d.ts', '.node', '.jsx', '', '.css', '.mts'];
const packages = ['one', 'two', '@s/one', '@s/two', 'one.js', '@types/one', '@types/s__one', 'three'];
export const conditions = ['import', 'require', 'default', 'node', 'types', 'browser'];

const file = () => pick(names) + pick(extensions);
const relative = () => './' + (maybe(0.3) ? pick(['lib', 'src', 'a']) + '/' : '') + file();

const target = depth => {
  const r = random();
  if (r < 0.55 || depth > 2) return relative();
  if (r < 0.6) return null;
  if (r < 0.65) return pick(['../x.js', '/abs.js', 'one', './node_modules/one/a.js', './a/../b.js', './', './lib', './././a.js', '']);
  if (r < 0.72) return Array.from({ length: below(4) }, () => target(depth + 1));
  return Object.fromEntries(some(conditions, 0.5).map(c => [c, target(depth + 1)]));
};
const withStar = value => JSON.parse(JSON.stringify(value).replace(/\.\/(a|b|index|lib|src)(?=[./"])/g, (m, n) => maybe(0.6) ? './*' : m));
const exportsField = () => {
  const r = random();
  if (r < 0.2) return relative();
  if (r < 0.35) return target(0);
  if (r < 0.4) return { '.': relative(), import: relative() };
  const out = {};
  for (let i = below(6); i >= 0; i--) {
    const k = random();
    if (k < 0.35) out['.'] = target(0);
    else if (k < 0.65) out['./' + pick(names) + (maybe(0.4) ? pick(extensions) : '')] = target(0);
    else if (k < 0.9) out['./' + (maybe(0.3) ? pick(['lib/', 'a', 'src/']) : '') + '*' + (maybe(0.4) ? pick(['.js', '/a', '.ts']) : '')] = withStar(target(0));
    else out[pick(['./lib/', './src/', './'])] = pick(['./lib/', './src/', './', './a']);
  }
  return out;
};
const importsField = () => {
  const out = {};
  for (let i = below(4); i >= 0; i--) {
    out[pick(['#a', '#b', '#lib/*', '#*', '#/a', '#src/*.js', '#lib/'])] = maybe(0.3) ? pick(['one', '@s/one', 'two/a', 'one/*', 'fs', './lib/']) : withStar(target(0));
  }
  return out;
};
const manifest = name => {
  if (maybe(0.04)) return pick(['', '{', '[]', '{"main": 1}', '﻿{"main": "./a.js"}']);
  const out = {};
  if (name && maybe(0.8)) out.name = name;
  if (maybe(0.5)) out.main = pick([relative(), relative().slice(2), 'lib', './', '.', 'missing', '']);
  if (maybe(0.2)) out.module = relative();
  if (maybe(0.2)) out.types = relative();
  if (maybe(0.4)) out.exports = exportsField();
  if (maybe(0.4)) out.imports = importsField();
  if (maybe(0.3)) {
    const browser = {};
    for (let i = below(3); i >= 0; i--) browser[pick([relative(), 'one', 'two', '@s/one', './lib'])] = pick([relative(), false, 'two', 'one', relative()]);
    out.browser = maybe(0.1) ? relative() : browser;
  }
  return JSON.stringify(out);
};

export const makeTree = () => {
  const files = {};
  const fill = (dir, count) => {
    for (let i = 0; i < count; i++) files[dir + (maybe(0.4) ? pick(['lib', 'src', 'a']) + '/' : '') + file()] = '';
  };
  const modules = dir => {
    for (const name of some(packages, 0.6)) {
      const at = `${dir}node_modules/${name}/`;
      if (maybe(0.06)) { files[`${dir}node_modules/${name}.js`] = ''; continue; }
      if (maybe(0.85)) files[at + 'package.json'] = manifest(maybe(0.9) ? name : 'other');
      fill(at, 4 + below(16));
      if (maybe(0.15)) fill(`${at}node_modules/${pick(packages)}/`, 3);
    }
  };
  if (maybe(0.8)) files['package.json'] = manifest('root');
  fill('', 16);
  modules('');
  if (maybe(0.7)) files['app/package.json'] = manifest('app');
  fill('app/', 24);
  if (maybe(0.5)) modules('app/');
  if (maybe(0.3)) fill('vendor/one/', 3);
  // A name is a file or a directory.
  for (const key of Object.keys(files)) {
    for (let at = path.posix.dirname(key); at !== '.'; at = path.posix.dirname(at)) delete files[at];
  }
  const makePaths = () => {
    const paths = {};
    for (let i = below(5); i >= 0; i--) paths[pick(['one', 'x', '@/*', '*', '~/*', 'lib*', 'one/*', '*.js', 'x/*/a'])] = Array.from({ length: 1 + below(2) }, () => pick(['./app/*', 'lib/*', './src/*', 'app/a', './one/*', 'app/*.ts', '${configDir}/app/*']));
    return paths;
  };
  const tsconfig = (extra = {}) => {
    const options = {};
    if (maybe(0.4)) options.baseUrl = pick(['.', './app', 'lib', '${configDir}/app']);
    if (maybe(0.7)) options.paths = makePaths();
    return JSON.stringify({ ...(maybe(0.85) ? { compilerOptions: options } : {}), ...extra }) + (maybe(0.1) ? ' // end' : '');
  };
  files['tsconfig.json'] = tsconfig({
    ...(maybe(0.5) ? { extends: pick(['./configs/base.json', './configs/base.json', './configs/base', './configs/base', ['./configs/base.json', './configs/other.json'], 'cfg', 'cfg/strict.json', 'cfg/strict', '@s/cfg', ...(maybe(0.2) ? ['./missing.json'] : [])]) } : {}),
    ...(maybe(0.4) ? { references: [{ path: pick(['./app', './app/tsconfig.json', './configs/other.json', ...(maybe(0.2) ? ['./missing'] : [])]) }] } : {}),
  });
  files['app/tsconfig.json'] = tsconfig();
  files['configs/base.json'] = tsconfig(maybe(0.2) ? { extends: './other.json' } : {});
  files['configs/other.json'] = tsconfig();
  files['node_modules/cfg/package.json'] = JSON.stringify(pick([{}, { tsconfig: './strict.json' }, { main: './strict.json' }, { exports: { '.': './strict.json', './strict': './strict.json' } }]));
  files['node_modules/cfg/tsconfig.json'] = tsconfig();
  files['node_modules/cfg/strict.json'] = tsconfig();
  files['node_modules/@s/cfg/tsconfig.json'] = tsconfig();
  const links = {};
  if (maybe(0.6)) links['node_modules/linked'] = '../app';
  if (maybe(0.4)) links['app/up'] = '../lib';
  if (maybe(0.3)) links['app/link.js'] = '../main.js';
  return { files, links };
};

export const makeRequest = (tree, from) => {
  const keys = Object.keys(tree.files).filter(k => !k.includes('node_modules'));
  const installed = Object.keys(tree.files).filter(k => k.includes('node_modules/') && !k.endsWith('package.json'));
  const r = random();
  const strip = s => maybe(0.5) ? s.replace(/(\.d)?\.\w+$/, '') : maybe(0.15) ? s.replace(/\.tsx?$/, '.js') : s;
  let out;
  if (maybe(0.25)) {
    out = path.posix.relative(from, strip(pick(keys)));
    if (!out.startsWith('.')) out = './' + out;
  } else if (maybe(0.2) && installed.length > 0) {
    out = strip(pick(installed)).replace(/^.*node_modules\//, '');
  } else if (r < 0.25) out = pick(['./', '../', './', '']) + strip(file());
  else if (r < 0.3) out = pick(['.', '..', './', '../', './lib', './lib/', './app', '../app/', '../app', '/']);
  else if (r < 0.35) out = './' + strip(pick(keys));
  else if (r < 0.55) out = pick(packages.concat('linked', 'app', 'root', 'other', 'missing', '@s'));
  else if (r < 0.8) out = pick(packages.concat('linked', 'app', 'root')) + '/' + (maybe(0.2) ? pick(['lib/', 'src/']) : '') + strip(file());
  else if (r < 0.87) out = pick(['#a', '#b', '#lib/a', '#lib/b.js', '#/a', '#', '#c', '#src/a.js']);
  else if (r < 0.93) out = pick(['@/a', '@/lib/a', '~/a', '~/b.js', 'x', 'lib/a', 'x/y/a', 'liba.js', 'libb', 'xa']);
  else if (r < 0.96) out = '<root>/' + strip(pick(keys));
  else out = pick(['fs', 'node:fs', 'fs/promises', '<root>', '/a', '/lib/a.js', 'one/', 'one/package.json', '.hidden', '...', './a/../b', './a//b', 'one//a']);
  if (maybe(0.06)) out += pick(['?x', '#y', '?x#y', '?', '#']);
  return out;
};

// writeTree writes a tree in a directory; a link the system does not let make is taken out of it.
export const writeTree = (tree, dir) => {
  for (const [name, text] of Object.entries(tree.files)) {
    fs.mkdirSync(path.dirname(path.join(dir, name)), { recursive: true });
    fs.writeFileSync(path.join(dir, name), text);
  }
  for (const [name, to] of Object.entries(tree.links)) {
    fs.mkdirSync(path.dirname(path.join(dir, name)), { recursive: true });
    try { fs.symlinkSync(to, path.join(dir, name)); } catch { delete tree.links[name]; }
  }
};
