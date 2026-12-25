module main

import importx
import json2
import os
import rules
import tsgo

// An ESLint configuration file (`eslint.config.js`, `.mjs`, `.cjs`, `.ts`…) is JavaScript, so
// ESLint itself resolves it: veslint runs `bun` once, in the directory of the configuration, with
// a script that asks the project's own ESLint which configuration applies to each file
// (`files`, `ignores`, the rules and options, `linterOptions`, and of `languageOptions` what
// decides the scopes of a file: the ecmaVersion, the sourceType, the globals and the parser
// options typescript-eslint's scope manager reads, and how the parser gets the types) and prints
// it as JSON. That JSON is also what
// `--print-config` prints, and `--config` accepts it back, so a saved copy needs no JavaScript
// runtime.

// eslint_resolver is the script: its arguments are the directory veslint runs in (ESLint's `cwd`:
// with `--config`, the patterns of the configuration are relative to it, as in `eslint -c`), the
// configuration file, a JSON file with the files to lint (absolute paths) and the mode: `lookup`
// when no `--config` was given (a directory to lint), where ESLint finds the configuration of each
// file as the eslint command does (the closest eslint.config.* from the file's directory up), and
// the given file is only where `eslint` and typescript-eslint are resolved from. The JSON may have
// `others` too, the files of the directories to lint (`roots`) that are not TypeScript's, as one text:
// they are looked at only when the configuration gives a language that is not JavaScript's to files with
// such names, and the ones in the language of @eslint/css are then in the result, after the files
// (css_files.v). `apart` are the paths that load the configurations of those files that none of the
// `files` has (FlatConfigs.apart). A configuration
// ESLint does not take gives `error`: what the eslint command prints for it (getErrorMessage of
// bin/eslint.js), which is the text of the message template of the error or, without one, its
// message (the command prints the stack too). `rules` are the rules veslint has: of the others of the
// plugins, a second line of the output has what ESLint validates the options of a comment with
// (AbsentRules in rules/absent_rules.v).
const eslint_resolver = "
import { ESLint } from 'eslint';
import { builtinRules } from 'eslint/use-at-your-own-risk';
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';
// Before them there is a `-`, or a path in older versions of bun.
const [cwd, configPath, listPath, mode, inputsPath] = process.argv.slice(-5);
// What the configuration or a plugin prints while it loads (eslint-plugin-vue loads
// @stylistic/eslint-plugin-js, whose deprecation notice is a console.log) would corrupt the JSON
// veslint reads from stdout: it goes to stderr, and only the result is written to stdout.
const writeResult = process.stdout.write.bind(process.stdout);
console.log = console.info = console.debug = console.error;
process.stdout.write = process.stderr.write.bind(process.stderr);
const { files, others: [list] = [], roots = [], apart = [], rules: known = [] } = JSON.parse(fs.readFileSync(listPath, 'utf8'));
// bun runs in the directory `eslint` is resolved from. The configuration is loaded in the one the eslint
// command would run in, for its relative paths.
const requireEslint = createRequire(path.join(process.cwd(), 'veslint.js'));
process.chdir(cwd);
// The files whose name ends with one of `ends`, of `others`: for each directory, its path with the
// separator and the names in it.
const othersWith = ends => {
  const groups = list === undefined || ends.length === 0 ? [] : list.split('\\0\\0').map(group => group.split('\\0'));
  return groups.flatMap(([dir, ...names]) => names.filter(name => ends.some(end => name.endsWith(end))).map(name => dir + name)).sort();
};
// With `inputsPath`, what the resolution depends on is written there for the cache of resolved
// configurations (config_cache.v): the modules loaded (in bun, require.cache has the ES modules too),
// the files read through fs or whose stat was taken (`reads`), the paths only asked whether they are
// there (`looked`), the directories listed (`listed`, and `projectDirs` for the globs of
// parserOptions.project, where only the directories and the .json files count), the environment
// variables read, with their values, and whether it depends on what no file tells (`changing`).
const reads = new Set();
const looked = new Set();
const listed = new Set();
const projectDirs = new Set();
const envRead = {};
let changing = false;
let findingProjects = false;
const { existsSync, readdirSync, readFileSync } = fs;
if (inputsPath) {
  // The file of the first function of the stack that is neither of this script nor of bun.
  const caller = () => {
    const { stackTraceLimit, prepareStackTrace } = Error;
    Error.stackTraceLimit = 10;
    Error.prepareStackTrace = undefined;
    const at = {};
    Error.captureStackTrace(at);
    const stack = String(at.stack);
    Error.stackTraceLimit = stackTraceLimit;
    Error.prepareStackTrace = prepareStackTrace;
    for (const line of stack.split('\\n')) {
      const file = /(?:^|[ (@])((?:\\/|[A-Za-z]:[\\\\/]).*?):\\d+:\\d+\\)?$/.exec(line)?.[1];
      if (file && !file.endsWith('[stdin]')) return file;
    }
    return '';
  };
  // ESLint looks for the eslint.config.* of each directory: config_lookups tells those.
  let eslintDir = '';
  try {
    eslintDir = path.dirname(requireEslint.resolve('eslint/package.json')) + path.sep;
  } catch {}
  const byEslint = () => eslintDir !== '' && caller().startsWith(eslintDir);
  const hook = (target, names, note) => {
    for (const name of names) {
      const original = target?.[name];
      if (typeof original !== 'function') continue;
      const hooked = function (...given) {
        note(given);
        return original.apply(this, given);
      };
      try {
        Object.defineProperties(hooked, Object.getOwnPropertyDescriptors(original));
        target[name] = hooked;
      } catch {}
    }
  };
  const named = file => {
    try {
      const name = file instanceof URL ? fileURLToPath(file) : Buffer.isBuffer(file) ? file.toString() : file;
      return typeof name === 'string' ? path.resolve(name) : undefined;
    } catch {}
  };
  const read = ([file]) => {
    const name = named(file);
    if (name) reads.add(name);
  };
  const stat = ([file]) => {
    const name = findingProjects ? undefined : named(file);
    if (name && !reads.has(name) && !byEslint()) reads.add(name);
  };
  const look = ([file]) => {
    const name = findingProjects ? undefined : named(file);
    if (name && !looked.has(name) && !reads.has(name) && !byEslint()) looked.add(name);
  };
  const list = ([file, options]) => {
    const name = named(file);
    if (!name) return;
    const found = findingProjects ? projectDirs : listed;
    found.add(name);
    if (!options?.recursive) return;
    try {
      for (const entry of readdirSync(name, { recursive: true, withFileTypes: true })) {
        if (entry.isDirectory()) found.add(path.join(entry.parentPath, entry.name));
      }
    } catch {}
  };
  hook(fs, ['readFileSync', 'readFile', 'createReadStream'], read);
  hook(fs.promises, ['readFile'], read);
  hook(fs, ['statSync', 'stat', 'lstatSync', 'lstat'], stat);
  hook(fs.promises, ['stat', 'lstat'], stat);
  hook(fs, ['existsSync', 'exists', 'accessSync', 'access'], look);
  hook(fs.promises, ['access'], look);
  hook(fs, ['readdirSync', 'readdir', 'opendirSync', 'opendir'], list);
  hook(fs.promises, ['readdir', 'opendir'], list);
  // The glob of bun lists the directories by itself: those its patterns can enter.
  const enter = (dir, depth, pattern) => {
    listed.add(dir);
    if (depth === 0) return;
    let entries = [];
    try {
      entries = readdirSync(dir, { withFileTypes: true });
    } catch {}
    for (const { name } of entries.filter(entry => entry.isDirectory())) {
      if (!['node_modules', '.git'].includes(name) || pattern.includes(name)) enter(path.join(dir, name), depth - 1, pattern);
    }
  };
  const glob = ([patterns, options]) => {
    for (const pattern of [patterns].flat()) {
      if (typeof pattern !== 'string') continue;
      const parts = pattern.split(/[\\/]/);
      const fixed = parts.findIndex(part => /[*?[{(!]/.test(part));
      const dir = path.resolve(named(options?.cwd ?? '.') ?? '.', parts.slice(0, fixed < 0 ? -1 : fixed).join('/') || (pattern.startsWith('/') ? '/' : '.'));
      const deep = pattern.includes('**') || /\\{[^}]*\\//.test(pattern);
      enter(dir, fixed < 0 ? 0 : deep ? Infinity : parts.length - fixed - 1, pattern);
    }
  };
  hook(fs, ['globSync', 'glob'], glob);
  hook(fs.promises, ['glob'], glob);
  // A command may answer anything the next time. The packages with binaries ask one which libc the
  // system has.
  const childProcess = require('node:child_process');
  hook(childProcess, ['execSync', 'exec', 'execFileSync', 'execFile', 'spawnSync', 'spawn', 'fork'], ([command, args]) => {
    if (!/\\b(?:ldd|getconf)\\b/.test([command, ...(Array.isArray(args) ? args : [])].join(' '))) changing = true;
  });
  // The date and random numbers count when a file of the project asks for them: a package that does it
  // (for the name of a temporary file, for a key) does not change the configuration with them.
  const changes = () => {
    if (changing) return;
    const file = caller();
    changing = file !== '' && !/[\\\\/]node_modules[\\\\/]/.test(file);
  };
  hook(Math, ['random'], changes);
  hook(globalThis.crypto, ['randomUUID', 'getRandomValues'], changes);
  const SystemDate = Date;
  hook(SystemDate, ['now'], changes);
  globalThis.Date = new Proxy(SystemDate, {
    construct(target, given, newTarget) {
      if (given.length === 0) changes();
      return Reflect.construct(target, given, newTarget);
    },
    apply(target, self, given) {
      changes();
      return Reflect.apply(target, self, given);
    },
  });
  SystemDate.prototype.constructor = Date;
  // The functions an ES module imports by their names are those of the module as bun has it, not those
  // of the object changed above: a mock of it, which is that object, reaches them.
  try {
    const { mock } = await import('bun:test');
    for (const [name, module] of Object.entries({ fs, 'fs/promises': fs.promises, child_process: childProcess })) {
      for (const given of [name, 'node:' + name]) mock.module(given, () => ({ ...module, default: module }));
    }
  } catch {}
  const note = (target, key) => {
    if (typeof key === 'string' && !Object.hasOwn(envRead, key)) envRead[key] = target[key] ?? null;
  };
  process.env = new Proxy(process.env, {
    get(target, key) {
      note(target, key);
      return target[key];
    },
    has(target, key) {
      note(target, key);
      return key in target;
    },
  });
}
// The files a module of the project imports or requires, or whose place it asks for, that are not
// there: with one of them, the configuration may be another.
const lookForMissing = files => {
  const loaded = new Set(files);
  const extensions = ['', '.js', '.mjs', '.cjs', '.ts', '.mts', '.cts', '.tsx', '.jsx', '.json'];
  for (const file of files) {
    if (/[\\\\/]node_modules[\\\\/]/.test(file) || !/\\.[cm]?[jt]sx?$/.test(file)) continue;
    let text = '';
    try {
      text = readFileSync(file, 'utf8');
    } catch {}
    for (const [, , specifier] of text.matchAll(/\\b(?:import|require|resolve|isPackageExists)\\s*\\(\\s*(['`\\x22])([^'`\\x22\\n]+)\\1/g)) {
      if (/^(?:\\.\\.?(?:[\\\\/]|$)|[\\\\/])/.test(specifier)) {
        const target = path.resolve(path.dirname(file), specifier);
        const names = extensions.map(extension => target + extension);
        if (!names.some(name => loaded.has(name))) names.forEach(name => looked.add(name));
        continue;
      }
      const name = /^(?:@[\\w.~-]+\\/)?[\\w.~-]+(?=\\/|$)/.exec(specifier)?.[0];
      if (!name) continue;
      for (let dir = path.dirname(file); ; dir = path.dirname(dir)) {
        const target = path.join(dir, 'node_modules', name);
        looked.add(target);
        if (existsSync(target) || dir === path.dirname(dir)) break;
      }
    }
  }
};
// The typescript-estree that typescript-eslint uses in this project: its resolveProjectList and
// the tsconfigRootDir it infers from where its configs were read.
let estree;
const loadEstree = () => {
  if (estree !== undefined) return estree;
  estree = null;
  try {
    const fromConfig = createRequire(path.resolve(configPath));
    let base = fromConfig;
    try {
      base = createRequire(fromConfig.resolve('typescript-eslint'));
    } catch {}
    const dir = path.dirname(base.resolve('@typescript-eslint/typescript-estree/package.json'));
    estree = {
      resolveProjectList: base(path.join(dir, 'dist', 'parseSettings', 'resolveProjectList.js')).resolveProjectList,
      getInferredTSConfigRootDir: base(path.join(dir, 'dist', 'parseSettings', 'candidateTSConfigRootDirs.js')).getInferredTSConfigRootDir,
    };
  } catch {}
  return estree;
};
// The tsconfigRootDir typescript-estree uses: the given one, the one it infers, or ESLint's cwd.
const rootDir = given => {
  if (typeof given.tsconfigRootDir === 'string') return path.resolve(given.tsconfigRootDir);
  try {
    return loadEstree()?.getInferredTSConfigRootDir?.() ?? cwd;
  } catch {
    return cwd;
  }
};
// The tsconfig files `parserOptions.project` names, as typescript-estree resolves them (in their
// order, with the globs expanded, relative to tsconfigRootDir: the given one, the one inferred, or
// ESLint's cwd), as absolute paths; `true` (the closest tsconfig.json of each file) when it names
// none.
const projectList = given => {
  const list = (Array.isArray(given.project) ? given.project : [given.project]).filter(p => typeof p === 'string');
  if (list.length === 0) return true;
  const resolver = loadEstree();
  const root = rootDir(given);
  let paths = [...new Set(list.map(p => path.resolve(root, p)))];
  if (resolver?.resolveProjectList) {
    findingProjects = true;
    try {
      paths = [...resolver.resolveProjectList({ project: list, projectFolderIgnoreList: given.projectFolderIgnoreList, tsconfigRootDir: root, singleRun: true }).values()];
    } catch {}
    findingProjects = false;
  }
  return paths.length > 0 ? paths : true;
};
// The settings of eslint-plugin-import-x can have resolvers, which are objects with functions: the
// ones veslint has of its own (importx/) cross with what they were made with. The object that
// createNodeResolver, createTypeScriptImportResolver, createOxcImportResolver or
// createViteImportResolver makes keeps its options to itself, so those functions are changed as they
// are loaded to leave them in `options`, and importXResolverCompat the resolver it was given in `legacy`.
Bun.plugin({
  name: 'veslint: eslint-plugin-import-x',
  setup(build) {
    build.onLoad({ filter: /[\\\\/](?:eslint-plugin-import-x[\\\\/]lib[\\\\/](?:index|node-resolver|utils[\\\\/]resolve)|eslint-import-resolver-typescript[\\\\/]lib[\\\\/]index|eslint-import-resolver-oxc[\\\\/]dist[\\\\/]index|eslint-import-resolver-vite[\\\\/]dist[\\\\/]index\\.cjs)\\.c?js$/ }, ({ path: file }) => {
      const contents = fs.readFileSync(file, 'utf8')
        .replace(/(export )?function (createNodeResolver|createOxcImportResolver)\\(/, '$1function $2(...given) {\\n  return Object.assign(createForVeslint(...given), { options: given[0] ?? null });\\n}\\nfunction createForVeslint(')
        .replace(/(export )?function importXResolverCompat\\(/, '$1function importXResolverCompat(...given) {\\n  const made = compatForVeslint(...given);\\n  return made === given[0] ? made : Object.assign(made, { legacy: given[0], options: given[1] ?? {} });\\n}\\nfunction compatForVeslint(')
        .replace(/(export )?const createTypeScriptImportResolver = /, '$1const createTypeScriptImportResolver = (...given) => Object.assign(createForVeslint(...given), { options: given[0] ?? null });\\nconst createForVeslint = ');
      if (!/\\.cjs(?:\\.js)?$/.test(file)) return { contents, loader: 'js' };
      // bun takes the text a plugin gives as an ES module: a CommonJS one is run here.
      const module = { exports: {} };
      new Function('exports', 'require', 'module', '__filename', '__dirname', contents)(module.exports, createRequire(file), module, file, path.dirname(file));
      const { createViteImportResolver } = module.exports;
      if (createViteImportResolver) module.exports.createViteImportResolver = given => Object.assign(createViteImportResolver(given), { options: given ?? null });
      return { exports: module.exports, loader: 'object' };
    });
  },
});
// The package of each resolver the configuration loaded, by its `resolve` function.
const resolverPackages = new Map();
const findResolverPackages = async () => {
  for (const file of Object.keys(require.cache)) {
    const name = /\\/((?:@[^/]+\\/)?eslint-import-resolver-(?:node(?=\\/index)|typescript(?=\\/lib\\/index)|(?!(?:node|typescript)\\/)[^/]+)|eslint-plugin-import-exports-imports-resolver)\\/(?!.*\\/node_modules\\/).*\\.[cm]?js$/.exec(file.replaceAll('\\\\', '/'))?.[1];
    if (!name) continue;
    try {
      const loaded = await import(file);
      for (const module of [loaded, loaded.default, require.cache[file]?.exports]) {
        if (typeof module?.resolve === 'function' && !resolverPackages.has(module.resolve)) resolverPackages.set(module.resolve, name);
      }
    } catch {}
  }
};
// A setting of eslint-plugin-import-x as JSON: a regular expression as its source and its flags, a
// resolver as its package or its name and its options, and any other function as `javascript: true`. Of
// a `viteConfig`, only what eslint-import-resolver-vite reads.
// `outer` are the objects it is in: one in itself throws, as JSON.stringify does.
const packageOf = async resolver => {
  if (!resolverPackages.has(resolver.resolve)) await findResolverPackages();
  return resolverPackages.get(resolver.resolve);
};
const viteParts = config => {
  if (!config || !['object', 'function'].includes(typeof config)) return config;
  const { root, publicDir, resolve } = config;
  return { root, publicDir, resolve: resolve && { alias: resolve.alias, extensions: resolve.extensions } };
};
const importSetting = async (value, outer = []) => {
  if (value instanceof RegExp) return { regexp: value.source, flags: value.flags };
  if (typeof value === 'function') return { javascript: true };
  if (value === null || typeof value !== 'object') return value;
  if (outer.includes(value)) throw new TypeError('cyclic setting');
  const inner = [...outer, value];
  if (Array.isArray(value)) return Promise.all(value.map(item => importSetting(item, inner)));
  if (value.interfaceVersion === 3) {
    return {
      interfaceVersion: 3,
      name: value.name,
      package: value.legacy ? await packageOf(value.legacy) : undefined,
      options: 'options' in value ? await importSetting(value.options, inner) : undefined,
    };
  }
  const out = {};
  for (const [key, item] of Object.entries(value)) {
    if (key === 'resolver' && typeof value.name === 'string' && item) {
      out[key] = { package: await packageOf(item) };
    } else {
      out[key] = await importSetting(key === 'viteConfig' ? viteParts(item) : item, inner);
    }
  }
  return out;
};
const readSettings = async given => {
  const settings = {};
  for (const [name, value] of Object.entries(given)) {
    try {
      settings[name] = name.startsWith('import-x/') ? await importSetting(value) : value;
    } catch {}
  }
  return settings;
};
const templateTokenizerName = tokenizer => {
  const pug = 'vue-eslint-parser-template-tokenizer-pug';
  const file =
    typeof tokenizer === 'function' ? Object.keys(require.cache).find(key => require.cache[key]?.exports === tokenizer) : String(tokenizer);
  if (file?.split(/[\\\\/]/).includes(pug)) return pug;
  return typeof tokenizer === 'function' ? tokenizer.name || 'a class' : file;
};
// The configurations ESLint loads, each a ConfigArray, to know the languages they have.
const configArrays = [];
try {
  const fromEslint = createRequire(requireEslint.resolve('eslint/package.json'));
  const { ConfigArray } = fromEslint('@eslint/config-array');
  const { normalize } = ConfigArray.prototype;
  ConfigArray.prototype.normalize = function (...given) {
    configArrays.push(this);
    return normalize.apply(this, given);
  };
} catch {}
// What the name of a file ends with where a matcher of `files` takes it: what follows the last wildcard of
// the pattern (`.css` for `**/*.css`), for each alternative in its braces; '' when it may be any name.
const endsOf = matcher => {
  if (typeof matcher === 'function') return [''];
  if (Array.isArray(matcher)) {
    // A file has to match all of them.
    const all = matcher.filter(one => typeof one === 'string' && !one.startsWith('!')).map(endsOf);
    return all.find(ends => !ends.includes('')) ?? [''];
  }
  if (matcher.includes('\\\\')) return [''];
  const [braces, inside] = /[{]([^{}]*)[}]/.exec(matcher) ?? [];
  if (braces === undefined) return [/[^/*?()[\\]{}!|]*$/.exec(matcher)[0]];
  return inside.includes(',') ? inside.split(',').flatMap(one => endsOf(matcher.replace(braces, () => one))) : [''];
};
// What the names of the files end with that those configurations may give a language that is not
// JavaScript's: the one of @eslint/css, or another. A pattern that takes every file (`**/*`), or an element
// without `files`, is for the files that some other pattern takes (ConfigArray's getConfigWithStatus).
const languageEnds = () => {
  if (configArrays.length === 0) {
    // There is no way to know.
    return { css: ['.css'], other: ['.json', '.jsonc', '.json5', '.md', '.markdown', '.html', '.htm', '.yml', '.yaml', '.toml'] };
  }
  const isUniversal = matcher => typeof matcher === 'string' && /^[*]$|^!|[/][*]{1,2}$/.test(matcher);
  const css = new Set();
  const other = new Set();
  for (const array of configArrays) {
    const elements = [...array].filter(element => element && typeof element === 'object');
    const some = elements.flatMap(({ files }) => (Array.isArray(files) ? files : []).filter(matcher => !isUniversal(matcher)).flatMap(endsOf));
    for (const { language, files } of elements) {
      if (typeof language !== 'string' || ['js/js', '@/js'].includes(language)) continue;
      const ends = Array.isArray(files) ? files.flatMap(matcher => (isUniversal(matcher) ? some : endsOf(matcher))) : some;
      for (const end of ends) (language.endsWith('/css') ? css : other).add(end);
    }
  }
  return { css: [...css], other: [...other] };
};
// The languages those configurations give to some files that are neither JavaScript's nor of CSS.
const otherLanguages = () => {
  const names = configArrays.flatMap(array => array.map(element => element?.language));
  return [...new Set(names)].filter(name => typeof name === 'string' && !['js/js', '@/js'].includes(name) && !name.endsWith('/css'));
};
// The language of a configuration, by the name its plugin has there; `css` when it is the one of
// @eslint/css.
const languages = new WeakMap();
const languageOf = config => {
  if (!languages.has(config)) languages.set(config, findLanguage(config));
  return languages.get(config);
};
const findLanguage = config => {
  for (const [namespace, plugin] of Object.entries(config.plugins ?? {})) {
    for (const [name, language] of Object.entries(plugin?.languages ?? {})) {
      if (namespace === '@' || language !== config.language) continue;
      const css = name === 'css' && (plugin.meta?.name === '@eslint/css' || language.constructor?.name === 'CSSLanguage');
      return { namespace, name: namespace + '/' + name, css };
    }
  }
  return { namespace: 'js', name: 'js/js', css: false };
};
// The closest eslint.config.* from a directory up, the one ESLint finds for its files.
const closestConfigs = new Map();
const closestConfig = dir => {
  if (!closestConfigs.has(dir)) {
    const names = ['js', 'mjs', 'cjs', 'ts', 'mts', 'cts'].map(extension => path.join(dir, 'eslint.config.' + extension));
    const parent = path.dirname(dir);
    closestConfigs.set(dir, names.find(name => existsSync(name)) ?? (parent === dir ? '' : closestConfig(parent)));
  }
  return closestConfigs.get(dir);
};
// Whether ESLint enters a directory with a configuration of its own (or in one): it finds it there when
// it walks the directories from one of `roots` and the configurations above do not ignore the one it is in.
const entered = new Map();
const isEntered = async (eslint, dir) => {
  const config = closestConfig(dir);
  if (config === '') return true;
  if (!entered.has(config)) {
    const own = path.dirname(config);
    const above = path.dirname(own);
    let enters = roots.some(root => (root + path.sep).startsWith(own + path.sep));
    if (!enters && above !== own && (await isEntered(eslint, above))) {
      await eslint.calculateConfigForFile(path.join(above, 'eslint.config.js'));
      const base = path.dirname(closestConfig(above));
      enters = !configArrays.find(array => array.basePath === base)?.isDirectoryIgnored(above);
    }
    entered.set(config, enters);
  }
  return entered.get(config);
};
// The functions of tailwind-csstree, which veslint has too (css/tailwind.v), by the place of each one in
// the customSyntax it makes: the ones made for each call have the same text and are not the same.
let tailwindFunctions;
const findTailwindFunctions = async () => {
  tailwindFunctions = new Map();
  const add = (value, place) => {
    if (typeof value === 'function') {
      if (!tailwindFunctions.has(place)) tailwindFunctions.set(place, new Set());
      tailwindFunctions.get(place).add(value).add(String(value));
    } else if (value !== null && typeof value === 'object') {
      for (const [key, item] of Object.entries(value)) add(item, place === '' ? key : place + '.' + key);
    }
  };
  for (const file of Object.keys(require.cache)) {
    if (!/\\/tailwind-csstree\\/(?!.*\\/node_modules\\/).*\\.[cm]?js$/.test(file.replaceAll('\\\\', '/'))) continue;
    try {
      const { tailwind3, tailwind4 } = await import(file);
      for (const extend of [tailwind3, tailwind4]) {
        if (typeof extend === 'function') add(extend({ types: {}, properties: {} }), '');
      }
    } catch {}
  }
};
// A customSyntax as data: what css-tree's fork reads of it. In the place of a function there is an
// object that names its package, when it is one of tailwind-csstree in its place, or true.
const syntaxData = (value, place) => {
  if (typeof value === 'function') {
    const known = tailwindFunctions.get(place);
    return known?.has(value) || known?.has(String(value)) ? { function: 'tailwind-csstree' } : true;
  }
  if (value === null || typeof value !== 'object') return value;
  if (Array.isArray(value)) return value.map((item, index) => syntaxData(item, place + '.' + index));
  return Object.fromEntries(Object.entries(value).map(([key, item]) => [key, syntaxData(item, place + '.' + key)]));
};
const syntaxKeys = ['generic', 'cssWideKeywords', 'units', 'types', 'properties', 'atrules', 'parseContext', 'scope', 'features', 'atrule', 'pseudo', 'node', 'tokenize'];
// The configuration of a .css file: `css` is the name of the plugin of @eslint/css in it.
const cssConfig = async (config, language) => {
  const { tolerant, customSyntax, templateEngineSyntax } = config.languageOptions ?? {};
  const languageOptions = {};
  if (tolerant !== undefined) languageOptions.tolerant = tolerant;
  if (templateEngineSyntax) languageOptions.templateEngineSyntax = templateEngineSyntax;
  if (customSyntax) {
    if (!tailwindFunctions) await findTailwindFunctions();
    languageOptions.customSyntax = Object.fromEntries(syntaxKeys.filter(key => key in customSyntax).map(key => [key, syntaxData(customSyntax[key], key)]));
  }
  const names = Object.entries(config.plugins ?? {}).filter(([namespace]) => namespace !== '@');
  return {
    css: language.namespace,
    language: language.name,
    rules: config.rules ?? {},
    linterOptions: config.linterOptions ?? {},
    languageOptions,
    pluginRules: names.flatMap(([namespace, plugin]) => Object.keys(plugin?.rules ?? {}).map(name => namespace + '/' + name)),
  };
};
try {
const eslint = new ESLint(mode === 'lookup' ? { cwd } : { cwd, overrideConfigFile: configPath });
const configs = [];
const indexes = new Map();
const pluginRules = new Set();
// Whether a configuration loads typescript-eslint's plugin (as `@typescript-eslint`): without it,
// a directive comment for one of its rules names a rule that does not exist.
let typescriptEslint = false;
const ruleDefaults = {};
const out = [];
// What JSON does not write of the options of a rule: Infinity (@stylistic's experimental rules) as the
// largest finite number, not null, and a regular expression (eslint-plugin-unicorn's `ignore`) as its
// source and its flags.
const finite = (key, value) => (value === Infinity ? Number.MAX_VALUE : value === -Infinity ? -Number.MAX_VALUE : value instanceof RegExp ? { regexp: value.source, flags: value.flags } : value);
// With inputsPath, what each file adds to pluginRules, typescriptEslint and ruleDefaults (each
// default as its JSON), for the cache, which makes the resolution of some of the files out of the
// resolution of more of them (config_cache.v): for each file the index of its part in `parts`, or
// -1 for a file ESLint does not lint.
const parts = [];
const partIndexes = new Map();
const fileParts = [];
// With reportUnusedInlineConfigs, ESLint compares the options of a configuration comment, on
// top of the default options of the rule, with the configured ones.
const addRuleDefaults = (config, part) => {
  const unusedInline = config.linterOptions?.reportUnusedInlineConfigs;
  if (!unusedInline || unusedInline === 'off') return;
  const withDefaults = (id, rule) => {
    const defaults = rule?.meta?.defaultOptions;
    if (Array.isArray(defaults) && defaults.length > 0) {
      ruleDefaults[id] = defaults;
      part.ruleDefaults[id] = JSON.stringify(defaults, finite);
    }
  };
  for (const [name, rule] of builtinRules) withDefaults(name, rule);
  for (const [namespace, plugin] of Object.entries(config.plugins ?? {})) {
    if (namespace === '@') continue;
    for (const [name, rule] of Object.entries(plugin?.rules ?? {})) withDefaults(namespace + '/' + name, rule);
  }
};
// The rules of the plugins that veslint does not have, by id, each as its JSON: the schema of its
// options, their default ones and its languages.
const knownRules = new Set(known);
const seenPlugins = new Map();
const absentRules = new Map();
const addAbsentRules = config => {
  for (const [namespace, plugin] of Object.entries(config.plugins ?? {})) {
    if (['@', '@typescript-eslint'].includes(namespace) || seenPlugins.get(namespace) === plugin) continue;
    seenPlugins.set(namespace, plugin);
    for (const name of Object.keys(plugin?.rules ?? {})) {
      const id = namespace + '/' + name;
      if (knownRules.has(id) || absentRules.has(id)) continue;
      const { schema, defaultOptions, languages } = plugin.rules[name]?.meta ?? {};
      try {
        absentRules.set(id, JSON.stringify({ schema, defaultOptions, languages }, finite));
      } catch {}
    }
  }
};
const configIndex = slim => {
  const key = JSON.stringify(slim, finite);
  if (!indexes.has(key)) {
    indexes.set(key, configs.length);
    configs.push(slim);
  }
  return indexes.get(key);
};
const addPart = part => {
  if (!inputsPath) return;
  const partKey = JSON.stringify(part);
  if (!partIndexes.has(partKey)) {
    partIndexes.set(partKey, parts.length);
    parts.push(part);
  }
  fileParts.push(partIndexes.get(partKey));
};
// A file that is not one of the kinds veslint lints as TypeScript: one in the language of
// @eslint/css has its configuration, and one in any other language only the name of it. What a
// configuration gives is made once for all its files: a customSyntax is large.
const cssConfigs = new Map();
const addOther = async (file, config) => {
  const language = languageOf(config);
  if (!language.css) {
    out.push({ path: file, language: language.name });
    fileParts.push(-1);
    return language.name;
  }
  if (!cssConfigs.has(config)) {
    const part = { pluginRules: [], typescriptEslint: false, ruleDefaults: {} };
    addRuleDefaults(config, part);
    addAbsentRules(config);
    cssConfigs.set(config, { index: configIndex(await cssConfig(config, language)), part });
  }
  const { index, part } = cssConfigs.get(config);
  out.push({ path: file, config: index });
  addPart(part);
  return language.name;
};
for (const file of files) {
  const config = (await eslint.isPathIgnored(file)) ? undefined : await eslint.calculateConfigForFile(file);
  if (!config) {
    // ESLint's own message for a file it does not lint.
    const [result] = await eslint.lintText('', { filePath: file, warnIgnored: true });
    out.push({ path: file, message: result?.messages[0]?.message ?? 'File ignored.' });
    fileParts.push(-1);
    continue;
  }
  if (languageOf(config).name !== 'js/js' || !/\\.(?:[cm]?ts|tsx|vue|svelte)$/i.test(file)) {
    await addOther(file, config);
    continue;
  }
  const part = { pluginRules: [], typescriptEslint: false, ruleDefaults: {} };
  for (const [namespace, plugin] of Object.entries(config.plugins ?? {})) {
    if (namespace === '@typescript-eslint') typescriptEslint = part.typescriptEslint = true;
    if (namespace === '@' || namespace === '@typescript-eslint') continue;
    for (const name of Object.keys(plugin?.rules ?? {})) {
      pluginRules.add(namespace + '/' + name);
      part.pluginRules.push(namespace + '/' + name);
    }
  }
  addRuleDefaults(config, part);
  addAbsentRules(config);
  // How typescript-eslint gets the types (createParseSettings of typescript-estree): the project
  // service, or the programs of `project` (or the ones given in `programs`); and, of the other
  // parser options, the ones typescript-eslint's parser gives its scope manager, and
  // isolatedDeclarations, which a rule reads.
  const given = config.languageOptions?.parserOptions ?? {};
  const service = given.projectService || (given.project && given.projectService !== false && process.env.TYPESCRIPT_ESLINT_PROJECT_SERVICE === 'true');
  const parserOptions = service ? { projectService: true } : given.project ? { project: projectList(given) } : given.programs ? { project: true } : {};
  // A file typescript-eslint finds in no project with these options: its parsing error says where
  // the file is from the tsconfigRootDir.
  if (!service && given.project) parserOptions.tsconfigRootDir = rootDir(given);
  if (service) {
    // `project` too is an error of typescript-estree's.
    if (given.project) parserOptions.project = true;
    // What decides whether a single run takes a file from a Program made for its tsconfig
    // instead of the project service (useSingleRunProgramForProjectService of typescript-estree).
    parserOptions.tsconfigRootDir = rootDir(given);
    const allowDefaultProject = typeof given.projectService === 'object' ? given.projectService?.allowDefaultProject : undefined;
    if (allowDefaultProject?.length) {
      parserOptions.projectService = { allowDefaultProject };
      // The options of the default project, which the files it has are linted with.
      for (const name of ['defaultProject', 'maximumDefaultProjectFileMatchCount_THIS_WILL_SLOW_DOWN_LINTING']) {
        if (given.projectService[name] !== undefined) parserOptions.projectService[name] = given.projectService[name];
      }
    }
    if (given.programs != null) parserOptions.programs = true;
    if (given.disallowAutomaticSingleRunInference) parserOptions.disallowAutomaticSingleRunInference = true;
  }
  // The program has the files with these extensions, and typescript-estree takes no program of a
  // single run for a file of the project service then.
  if ((service || given.project) && given.extraFileExtensions?.length) parserOptions.extraFileExtensions = given.extraFileExtensions;
  for (const name of ['sourceType', 'lib', 'jsxPragma', 'jsxFragmentName', 'isolatedDeclarations']) {
    if (given[name] !== undefined) parserOptions[name] = given[name];
  }
  for (const name of ['globalReturn', 'jsx']) {
    if (given.ecmaFeatures?.[name] !== undefined) (parserOptions.ecmaFeatures ??= {})[name] = given.ecmaFeatures[name];
  }
  // What vue-eslint-parser (vueFeatures) and svelte-eslint-parser (svelteFeatures, svelteConfig)
  // parse with, as JSON writes it: a function in it is left out (a function in their place is an
  // empty object, which is what they read of it).
  for (const name of ['vueFeatures', 'svelteFeatures', 'svelteConfig']) {
    if (given[name] === undefined) continue;
    try {
      parserOptions[name] = JSON.parse(JSON.stringify(given[name]) ?? '{}');
    } catch {}
  }
  // The template tokenizers of vue-eslint-parser, one for each `lang`: the module of each one, by its
  // package when it is the one veslint has (vue/pug.v), or the name of its class.
  if (given.templateTokenizer && typeof given.templateTokenizer === 'object') {
    parserOptions.templateTokenizer = {};
    for (const [lang, tokenizer] of Object.entries(given.templateTokenizer)) {
      if (tokenizer) parserOptions.templateTokenizer[lang] = templateTokenizerName(tokenizer);
    }
  }
  // What eslint-plugin-import-x reads other modules with: the parser of the file, and the paths from
  // where it looks for the tsconfig.json of `esModuleInterop` (getTsconfigWithContext of
  // eslint-import-context; true is the file). The parser the typescript-eslint package exports has no
  // `parse`, which changes what the plugin says of a module that does not parse.
  if (Object.entries(config.rules ?? {}).some(([id, value]) => id.startsWith('import-x/') && ![0, 'off'].includes([value].flat()[0]))) {
    const parser = config.languageOptions?.parser;
    const name = parser?.meta?.name;
    if (name && name !== 'typescript-eslint/parser') parserOptions.importXParser = name;
    if (parser && !('parse' in parser)) parserOptions.importXNoParse = true;
    const projects = given.project ? [given.project].flat() : [];
    const root = given.tsconfigRootDir || process.cwd();
    parserOptions.importXTsconfigs = given.project ? projects.map(project => (project === true ? true : path.resolve(root, String(project)))) : [root];
  }
  const languageOptions = {
    ecmaVersion: config.languageOptions?.ecmaVersion,
    sourceType: config.languageOptions?.sourceType,
    globals: config.languageOptions?.globals ?? {},
    parserOptions,
  };
  const slim = { rules: config.rules ?? {}, linterOptions: config.linterOptions ?? {}, languageOptions };
  // The shared settings, which rules read (context.settings: eslint-plugin-perfectionist's
  // `perfectionist`), when there are any; what JSON cannot write (a function) is left out.
  if (config.settings && Object.keys(config.settings).length > 0) {
    const settings = await readSettings(config.settings);
    try {
      slim.settings = JSON.parse(JSON.stringify(settings));
    } catch {
      slim.settings = {};
      for (const [name, value] of Object.entries(settings)) {
        try {
          slim.settings[name] = JSON.parse(JSON.stringify(value) ?? 'null');
        } catch {}
      }
    }
  }
  const entry = { path: file, config: configIndex(slim) };
  // A function as parserOptions.svelteConfig.compilerOptions.runes, which JSON leaves out of the
  // configuration: svelte-eslint-parser (isRunesAsParseContext, with parserOptions.filePath)
  // and eslint-plugin-svelte (getWarningsFromCode, with context.filename) call it with the path
  // ESLint lints the file under, which is this one. So it is called here for each .svelte file
  // and what it gives is kept with the file (svelteConfigRunes): true and false, which decide; a
  // string or a finite number as it is; anything else as 1 or 0 by whether it is truthy, which is
  // all they read of it; nothing for null or undefined, which leave runes unset.
  const runes = given.svelteConfig?.compilerOptions?.runes;
  if (typeof runes === 'function' && file.toLowerCase().endsWith('.svelte')) {
    const value = runes({ filename: file });
    if (value != null) {
      entry.svelteConfigRunes = ['boolean', 'string'].includes(typeof value) || Number.isFinite(value) ? value : value ? 1 : 0;
    }
  }
  out.push(entry);
  addPart(part);
}
// The files of the directories that are not TypeScript's, where a configuration gives a language to
// files with such names. The paths `apart` load the ones that nothing has loaded yet.
const isLookup = mode === 'lookup';
for (const file of apart) {
  if (!isLookup || (await isEntered(eslint, path.dirname(file)))) await eslint.calculateConfigForFile(file);
}
const ends = languageEnds();
const found = [];
if (ends.css.length + ends.other.length > 0) {
  const reached = new Set();
  for (const file of isLookup ? [...files, ...apart] : []) {
    const config = closestConfig(path.dirname(file));
    if (!reached.has(config) && (await isEntered(eslint, path.dirname(file)))) reached.add(config);
  }
  const given = new Set(files);
  const isWanted = file => !given.has(file) && (!isLookup || reached.has(closestConfig(path.dirname(file))));
  const seen = new Set();
  const addFound = async (file, every) => {
    const config = (await eslint.isPathIgnored(file)) ? undefined : await eslint.calculateConfigForFile(file);
    if (!config) return;
    const language = languageOf(config);
    // Of the files in a language veslint does not have, one of each language is enough to say so.
    if (language.name === 'js/js' || (!language.css && !every && seen.has(language.name))) return;
    seen.add(language.name);
    found.push(file);
    await addOther(file, config);
  };
  const looked = new Set(othersWith(ends.css).filter(isWanted));
  for (const file of looked) await addFound(file, true);
  const rest = otherLanguages();
  for (const file of othersWith(ends.other)) {
    if (rest.every(name => seen.has(name))) break;
    if (!looked.has(file) && isWanted(file)) await addFound(file, false);
  }
}
const result = { eslint: ESLint.version, pluginRules: [...pluginRules].sort(), typescriptEslint, configs, files: out };
if (Object.keys(ruleDefaults).length > 0) {
  result.ruleDefaults = Object.fromEntries(Object.entries(ruleDefaults).sort(([a], [b]) => (a < b ? -1 : 1)));
}
const absent = [...absentRules].map(([id, text]) => JSON.stringify(id) + ':' + text).join(',');
writeResult(JSON.stringify(result, finite) + (absent ? '\\n{' + absent + '}' : ''));
if (inputsPath) {
  const modules = Object.keys(require.cache).map(key => key.split('?')[0]).filter(key => path.isAbsolute(key));
  const loaded = [...new Set([...modules, ...reads])];
  lookForMissing(modules);
  const inputs = { files: loaded, looked: [...looked], listed: [...listed], projectDirs: [...projectDirs], changing, env: envRead, parts, fileParts };
  if (ends.css.length + ends.other.length > 0) Object.assign(inputs, { others: found, ends });
  fs.writeFileSync(inputsPath, JSON.stringify(inputs));
}
} catch (error) {
  // An error of ESLint about the configuration has a message template, or names the key that is
  // wrong; any other error is not for veslint to word.
  let message = error instanceof Error ? error.message : '';
  if (typeof error?.messageTemplate === 'string') {
    try {
      const messages = path.join(path.dirname(requireEslint.resolve('eslint/package.json')), 'messages');
      message = requireEslint(path.join(messages, error.messageTemplate + '.js'))(error.messageData || {});
    } catch {}
  } else if (!message.startsWith('Key ')) {
    throw error;
  }
  writeResult(JSON.stringify({ error: message }));
}
"

const eslint_config_extensions = ['.js', '.mjs', '.cjs', '.ts', '.mts', '.cts']

// ConfigEntry is one of the configurations of a run: the rules veslint applies to the files it is
// for, ESLint's linterOptions and, of its languageOptions, what decides the scopes of a file.
struct ConfigEntry {
	setup         RuleSetup
	report_unused int = 1 // reportUnusedDisableDirectives: 0 off, 1 warn, 2 error
	// reportUnusedInlineConfigs (0 off, 1 warn, 2 error) and the `rules` section as it is: what
	// a configuration comment is compared with.
	report_unused_inline int
	all_rules            map[string]json2.Any
	no_inline_config     bool
	language             rules.LanguageOptions
	plugins              []string // the namespaces of its plugins, when the configuration lists them
	// The parser gets the types from the programs of `parserOptions.project`, not from the project
	// service: the current directory of such a program is the one ESLint runs in.
	project_programs bool
	// The parser gets the types from the project service, which in a single run leaves a file to a
	// Program made for its tsconfig (service_program_root is then the tsconfigRootDir, where the
	// search for that tsconfig stops); empty when it never does (see single_run_program_root).
	service_program_root string
	// The tsconfig files `parserOptions.project` names (absolute paths), of which a file takes the
	// first one that has it; empty for the closest tsconfig of each file.
	projects []string
	// The extraFileExtensions of the parser: the program has the files with them.
	extra_extensions []string
	// The shared settings of the configuration (`settings`), which rules read.
	settings map[string]json2.Any
	// Where typescript-eslint gets the types (projects.v), its options of the project service and
	// the tsconfigRootDir (absolute; '' for the current directory).
	types                 TypeSource
	tsconfig_root         string
	allow_default_project []string
	default_project       string
	default_project_limit int = default_project_file_limit
	// Why typescript-eslint's parser stops its files ('' when it does not: service_options_problem).
	service_problem string
	// The configuration of .css files (css_config_entry): what it says of the language, why veslint
	// cannot lint them with it ('' when it can), and the rules of the plugins it has, when ESLint
	// resolved it.
	css          rules.CssOptions
	css_problem  string
	plugin_rules []string
}

// root_dir is the tsconfigRootDir of a configuration.
fn (e ConfigEntry) root_dir() string {
	return if e.tsconfig_root != '' { e.tsconfig_root } else { os.getwd() }
}

// default_project_file_limit is how many files typescript-eslint takes from the default project at
// most (DEFAULT_PROJECT_MATCHED_FILES_THRESHOLD of @typescript-eslint/project-service).
const default_project_file_limit = 8

// TypeOptions is what a configuration says of where typescript-eslint gets the types.
struct TypeOptions {
	types TypeSource
	// The tsconfigRootDir (absolute), '' when not given.
	root string
	// The patterns of `projectService.allowDefaultProject`, the tsconfig of the default project's
	// options (`defaultProject`, tsconfig.json by default, from the tsconfigRootDir) and how many
	// files the default project may have (maximumDefaultProjectFileMatchCount_THIS_WILL_SLOW_DOWN_LINTING).
	allow_default_project []string
	default_project       string = 'tsconfig.json'
	default_project_limit int    = default_project_file_limit
	// What is wrong with them (service_options_problem).
	problem string
}

// type_options reads, from the `languageOptions.parserOptions` of a configuration, where
// typescript-eslint gets the types (createParseSettings of typescript-estree): the project service
// when `projectService` is set, else the programs of `project` (or of `programs`), else none when
// `projectService` is given (false) and `fallback` when nothing is; with the tsconfigRootDir
// (relative to `base`) and the options of the project service.
fn type_options(config map[string]json2.Any, base string, fallback TypeSource) TypeOptions {
	mut options := map[string]json2.Any{}
	if language := config['languageOptions'] {
		if language is map[string]json2.Any {
			if parser := language.as_map()['parserOptions'] {
				if parser is map[string]json2.Any {
					options = parser.as_map().clone()
				}
			}
		}
	}
	mut root := ''
	if given := options['tsconfigRootDir'] {
		if given is string {
			root = if os.is_abs_path(given) {
				given
			} else {
				os.abs_path(os.join_path(base, given))
			}
		}
	}
	service := options['projectService'] or { json2.Any(false) }
	if js_truthy(service) {
		mut patterns := []string{}
		mut default_project := 'tsconfig.json'
		mut limit := default_project_file_limit
		if service is map[string]json2.Any {
			settings := service.as_map()
			if listed := settings['allowDefaultProject'] {
				if listed is []json2.Any {
					patterns = listed.map(it.str())
				}
			}
			if given := settings['defaultProject'] {
				if given is string {
					default_project = given
				}
			}
			if given := settings['maximumDefaultProjectFileMatchCount_THIS_WILL_SLOW_DOWN_LINTING'] {
				if given is i64 || given is f64 || given is int {
					limit = given.int()
				}
			}
		}
		return TypeOptions{
			types:                 .service
			root:                  root
			allow_default_project: patterns
			default_project:       default_project
			default_project_limit: limit
			problem:               service_options_problem(patterns, js_truthy(options['project'] or {
				json2.Any(false)
			}))
		}
	}
	if js_truthy(options['project'] or { json2.Any(false) }) || 'programs' in options {
		return TypeOptions{
			types: .project
			root:  root
		}
	}
	return TypeOptions{
		types: if 'projectService' in options || 'project' in options { .none } else { fallback }
		root:  root
	}
}

// language_options reads the `languageOptions` of a configuration.
fn language_options(config map[string]json2.Any) rules.LanguageOptions {
	return rules.parse_language_options(config['languageOptions'] or {
		json2.Any(map[string]json2.Any{})
	})
}

// uses_project_programs reads, from the `languageOptions` of a configuration, how typescript-eslint
// gets the types (createParseSettings of typescript-estree): from the project service when
// `parserOptions.projectService` is set, and otherwise from the programs of `project` (or the ones
// of `programs`), which is what this tells.
fn uses_project_programs(config map[string]json2.Any) bool {
	language := config['languageOptions'] or { return false }
	if language !is map[string]json2.Any {
		return false
	}
	parser := language.as_map()['parserOptions'] or { return false }
	if parser !is map[string]json2.Any {
		return false
	}
	options := parser.as_map()
	if js_truthy(options['projectService'] or { json2.Any(false) }) {
		return false
	}
	return js_truthy(options['project'] or { json2.Any(false) }) || 'programs' in options
}

// extra_extensions_of are the extraFileExtensions of the parser options of a configuration.
fn extra_extensions_of(config map[string]json2.Any) []string {
	language := config['languageOptions'] or { return [] }
	if language !is map[string]json2.Any {
		return []
	}
	parser := language.as_map()['parserOptions'] or { return [] }
	if parser !is map[string]json2.Any {
		return []
	}
	extensions := parser.as_map()['extraFileExtensions'] or { return [] }
	return if extensions is []json2.Any { extensions.map(it.str()) } else { [] }
}

// single_run_program_root ports the options part of when typescript-estree takes a file of the
// project service from a Program made for its tsconfig in a single run
// (useSingleRunProgramForProjectService and inferSingleRun of typescript-estree 8.77.0): with
// the project service, no `allowDefaultProject` (share_project_service, which has those of the one
// the files share), no `extraFileExtensions` and no `programs`, unless `TSESTREE_SINGLE_RUN` is
// "false", or `disallowAutomaticSingleRunInference` without `TSESTREE_SINGLE_RUN` "true"
// (is_single_run decides the rest). It gives the
// tsconfigRootDir (the resolver adds it to the parser options, and a saved resolved JSON has it
// relative to `base`, its directory; the current directory without it), or '' when the project
// service is used.
fn single_run_program_root(config map[string]json2.Any, base string) string {
	mut options := map[string]json2.Any{}
	if language := config['languageOptions'] {
		if language is map[string]json2.Any {
			if parser := language.as_map()['parserOptions'] {
				if parser is map[string]json2.Any {
					options = parser.as_map().clone()
				}
			}
		}
	}
	// Without `projectService` veslint still gets the types as the project service does (only
	// `project` makes it use the programs of the tsconfig files: project_programs).
	if extensions := options['extraFileExtensions'] {
		if extensions is []json2.Any && extensions.len > 0 {
			return ''
		}
	}
	if programs := options['programs'] {
		if programs !is json2.Null {
			return ''
		}
	}
	env := os.getenv('TSESTREE_SINGLE_RUN')
	if env == 'false' || (env != 'true'
		&& js_truthy(options['disallowAutomaticSingleRunInference'] or { json2.Any(false) })) {
		return ''
	}
	if root := options['tsconfigRootDir'] {
		if root is string {
			return if os.is_abs_path(root) { root } else { os.abs_path(os.join_path(base, root)) }
		}
	}
	return os.getwd()
}

// is_single_run ports the rest of inferSingleRun: not with `TSESTREE_SINGLE_RUN` "false" (as
// RuleTester lints, which tests/upstream_check.py emulates), and then `TSESTREE_SINGLE_RUN` "true",
// or the eslint command (which veslint stands for) without --fix.
fn is_single_run(fix bool) bool {
	setting := os.getenv('TSESTREE_SINGLE_RUN')
	if setting == 'false' {
		return false
	}
	return setting == 'true' || !fix
}

// single_run_tsconfig ports the rest of useSingleRunProgramForProjectService: the tsconfig.json or
// jsconfig.json closest to the file (getProjectConfigFiles, which looks up to `root`, the
// tsconfigRootDir), when it has no project references (the raw file: they are not inherited
// through `extends`); '' when the project service lints the file.
fn single_run_tsconfig(file string, root string) string {
	mut directory := os.dir(file)
	for {
		for name in ['tsconfig.json', 'jsconfig.json'] {
			candidate := os.join_path(directory, name)
			if os.exists(candidate) {
				if tsconfig_has_references(candidate) {
					return ''
				}
				return candidate
			}
		}
		parent := tsgo.parent_dir(directory)
		if parent.len <= 1 || parent == directory || parent.len < root.len {
			return ''
		}
		directory = parent
	}
	return ''
}

// tsconfig_has_references: the `references` of a tsconfig (JSON with comments and trailing
// commas, as ts.readConfigFile reads it) are not empty.
fn tsconfig_has_references(path string) bool {
	text := os.read_file(path) or { return false }
	parsed := json2.decode[json2.Any](tsgo.strip_jsonc(text)) or { return false }
	if parsed is map[string]json2.Any {
		if references := parsed.as_map()['references'] {
			return references is []json2.Any && references.len > 0
		}
	}
	return false
}

// named_projects_of reads the tsconfig files `parserOptions.project` names in a configuration: a
// path or a list of them, relative to `base` when they are not absolute; none for `true` (the
// closest tsconfig.json of each file) and for a pattern with globs, which only the resolved form
// has expanded.
fn named_projects_of(config map[string]json2.Any, base string) []string {
	language := config['languageOptions'] or { return []string{} }
	if language !is map[string]json2.Any {
		return []string{}
	}
	parser := language.as_map()['parserOptions'] or { return []string{} }
	if parser !is map[string]json2.Any {
		return []string{}
	}
	project := parser.as_map()['project'] or { return []string{} }
	items := match project {
		[]json2.Any { project }
		string { [json2.Any(project)] }
		else { []json2.Any{} }
	}
	mut out := []string{}
	for item in items {
		if item !is string {
			continue
		}
		path := item.str()
		if path.contains_any('*?[]{}!') {
			return []string{}
		}
		abs := if os.is_abs_path(path) { path } else { os.abs_path(os.join_path(base, path)) }
		if abs !in out {
			out << abs
		}
	}
	return out
}

// config_settings reads the `settings` of a configuration: an object, or none.
fn config_settings(config map[string]json2.Any) map[string]json2.Any {
	settings := config['settings'] or { return map[string]json2.Any{} }
	if settings is map[string]json2.Any {
		return settings.as_map()
	}
	return map[string]json2.Any{}
}

// js_truthy: the value counts as true in JavaScript.
fn js_truthy(value json2.Any) bool {
	if value is json2.Null {
		return false
	}
	return value.json_str() !in ['false', '0', '""']
}

// LoadedConfig is what `--config` gives: the configurations, the one of each file (by absolute
// path), the files ESLint does not lint with its message for them, and the rules of the other
// plugins when ESLint resolved the configuration.
struct LoadedConfig {
	configs        []ConfigEntry
	file_config    map[string]int
	file_notes     map[string]string
	plugin_rules   []string
	strict_plugins bool
	// Whether ESLint's configuration loads typescript-eslint's plugin; a resolved configuration
	// saved by an older veslint does not say, and has it.
	typescript_eslint bool = true
	// The default options (meta.defaultOptions) of the rules that have them, when ESLint
	// resolved the configuration and some part of it has reportUnusedInlineConfigs.
	rule_defaults map[string]json2.Any
	// What a function given as parserOptions.svelteConfig.compilerOptions.runes gave for each
	// .svelte file (absolute path) the resolver called it for (svelteConfigRunes; see
	// eslint_resolver and file_language).
	file_runes map[string]json2.Any
	resolved   string // the resolved JSON, for --print-config (printed_configuration)
	// The rules of its plugins that veslint does not have.
	absent_rules &rules.AbsentRules = unsafe { nil }
	only_rule    string // the rule of --rule, the only one that runs
	// The files (absolute paths) allowDefaultProject matches (share_project_service).
	default_project map[string]bool
	// What to say of a configuration that is taken with a part of it left out.
	warning string
	// The files of the directories of the run that are linted as CSS besides `files`.
	others []FilePath
	// The files (absolute paths) that ESLint lints with the configuration and veslint does not, and
	// what to say of them (css_files.v).
	unlinted map[string]bool
	notices  []string
}

// has_others tells whether there are files that ESLint lints under a directory without TypeScript files;
// they can be ones given by name too.
fn (l &LoadedConfig) has_others(dir string) bool {
	return l.has_unlinted(dir) || l.file_config.keys().any(is_inside(it, dir))
}

// has_unlinted tells whether there are files under a directory that ESLint lints and veslint does not.
fn (l &LoadedConfig) has_unlinted(dir string) bool {
	return l.unlinted.len > 0 && l.unlinted.keys().any(is_inside(it, dir))
}

// is_css tells whether a file (absolute path) is CSS for its configuration.
fn (l &LoadedConfig) is_css(abs_path string) bool {
	index := l.file_config[abs_path] or { return rules.is_css_path(abs_path) }
	return index < l.configs.len && l.configs[index].css.plugin != ''
}

// lints_none tells whether none of `files` is linted: ESLint does not (they are ignored, or no
// configuration is for them) or veslint does not (`unlinted`). There are no rules then, and the result
// is ESLint's message for each one of the first.
fn (l &LoadedConfig) lints_none(files []string) bool {
	return (files.len > 0 || l.unlinted.len > 0)
		&& files.all(os.abs_path(it) in l.file_notes || os.abs_path(it) in l.unlinted)
}

// config_entry is the configuration of a file (absolute path).
fn (l &LoadedConfig) config_entry(abs_path string) ConfigEntry {
	index := l.file_config[abs_path] or { 0 }
	return if index < l.configs.len { l.configs[index] } else { ConfigEntry{} }
}

// named_projects are the tsconfig files `parserOptions.project` names in the configuration of a
// file (absolute path); empty for the closest tsconfig.
fn (l &LoadedConfig) named_projects(abs_path string) []string {
	index := l.file_config[abs_path] or { return []string{} }
	return l.configs[index].projects
}

// tsconfig_root_dir is the `parserOptions.tsconfigRootDir` of a configuration, or the current
// directory (typescript-estree's default without one it can infer).
fn tsconfig_root_dir(config map[string]json2.Any) string {
	language := config['languageOptions'] or { return os.getwd() }
	if language is map[string]json2.Any {
		if parser := language.as_map()['parserOptions'] {
			if parser is map[string]json2.Any {
				if root := parser.as_map()['tsconfigRootDir'] {
					if root is string {
						return root
					}
				}
			}
		}
	}
	return os.getwd()
}

fn (l &LoadedConfig) lint_config(index int) rules.LintConfig {
	entry := l.configs[index]
	css := entry.css.plugin != ''
	return rules.LintConfig{
		rules:                entry.setup.rules.map(rules.RuleSetting{
			name:     it.name
			severity: if it.error { 2 } else { 1 }
			options:  it.options
			throws:   it.throws
		})
		places:               if css {
			rules.css_rule_places(entry.all_rules, entry.css.plugin)
		} else {
			rules.rule_places(entry.all_rules)
		}
		base_options:         entry.setup.base_options
		off_problems:         entry.setup.off_problems
		other_active:         entry.setup.ignored
		only_rule:            l.only_rule
		plugin_rules:         if css { entry.plugin_rules } else { l.plugin_rules }
		strict_plugins:       l.strict_plugins
		typescript_eslint:    if css && l.strict_plugins {
			entry.plugin_rules.any(it.starts_with(typescript_eslint_prefix))
		} else {
			l.typescript_eslint
		}
		plugins:              entry.plugins
		report_unused:        entry.report_unused
		report_unused_inline: entry.report_unused_inline
		all_rules:            entry.all_rules
		rule_defaults:        l.rule_defaults
		no_inline_config:     entry.no_inline_config
		language:             entry.language
		settings:             entry.settings
		program_directory:    if entry.project_programs { os.getwd() } else { '' }
		project_programs:     entry.project_programs
		program_ast:          entry.types in [.service, .project]
		no_program:           entry.types == .none
		css:                  entry.css
		absent_rules:         l.absent_rules
	}
}

// printed_configuration is what --print-config prints: the resolved JSON, with what ESLint said of the
// rules veslint does not have, so that a saved copy validates their options too.
fn (l &LoadedConfig) printed_configuration() string {
	text := l.absent_rules.text()
	if text == '' || !l.resolved.ends_with('}') {
		return l.resolved
	}
	return l.resolved[..l.resolved.len - 1] + ',"absentRules":' + text + '}'
}

// load_config_for loads `--config path` for the files of the run: an ESLint configuration file
// (resolved with bun), a resolved JSON, or a JSON with a `rules` section, which is for every file
// (and may have `linterOptions` and `languageOptions` sections, as the output of
// `eslint --print-config` does).
// The server's requests take the resolution of their files out of a cached resolution of more
// files when there is one, and out of the resolutions the server keeps in `memo` (resolve_cached).
fn load_config_for(path string, files []string, mut memo ResolutionMemo) !LoadedConfig {
	return load_config_resolving(path, files, []OtherFiles{}, false, true, mut memo)
}

// load_config_with is load_config_for; with `lookup`, `path` is an ESLint configuration file that
// was found, not given, and ESLint finds the configuration of each file itself (see
// eslint_resolver). `others` are the files of the directories of the run that ESLint lints only in
// another language, which has to be in the configuration (css_files.v): the ones veslint lints with it
// are then in LoadedConfig.others.
fn load_config_with(path string, files []string, others []OtherFiles, lookup bool) !LoadedConfig {
	mut memo := ResolutionMemo{}
	return load_config_resolving(path, files, others, lookup, false, mut memo)
}

// load_config_resolving is load_config_with; `reuse` is resolve_cached's.
fn load_config_resolving(path string, files []string, others []OtherFiles, lookup bool, reuse bool, mut memo ResolutionMemo) !LoadedConfig {
	if os.file_ext(path) in eslint_config_extensions {
		if !os.is_file(path) {
			return error('cannot read ${path}')
		}
		resolved := resolve_cached(os.abs_path(path), files.map(os.abs_path(it)), others,
			lookup, reuse, mut memo)!
		// What loaded_from_resolved makes of a resolution depends on it and on the files and the
		// configuration as given (the directory of the process does not change).
		if kept := memo.loaded_config(resolved, path, files) {
			return kept
		}
		loaded := LoadedConfig{
			...loaded_from_resolved(resolved.text, path, os.dir(os.abs_path(path)), files, others)!
			absent_rules: rules.new_absent_rules(resolved.absent_rules)
		}
		memo.keep_loaded(resolved, path, files, loaded)
		return loaded
	}
	text := os.read_file(path) or { return error('cannot read ${path}: ${err.msg()}') }
	root := json2.decode[json2.Any](text) or {
		return error('${path}: not valid JSON (${err.msg()})')
	}
	if root is map[string]json2.Any && 'configs' in root && 'files' in root {
		return loaded_from_resolved(text, path, os.dir(os.abs_path(path)), files, others)!
	}
	return json_configuration(root, path, files, others)!
}

// Resolution is what the resolver prints: the resolved JSON, and the JSON of the rules of the plugins
// that veslint does not have ('' for none), which is read only when a comment gives options to one.
struct Resolution {
	text         string
	absent_rules string
}

// split_resolution reads what the resolver prints: the resolved JSON in a line, and the other in the
// next one.
fn split_resolution(output string) Resolution {
	text, absent_rules := output.split_once('\n') or { output, '' }
	return Resolution{text, absent_rules}
}

// resolve_with_bun runs the resolver with bun. `eslint` is resolved from the directory of the
// configuration (the project's own ESLint), or from VESLINT_ESLINT_DIR when it is set.
fn resolve_with_bun(config_path string, files []string, others []OtherFiles, lookup bool) !Resolution {
	return resolve_with_bun_inputs(config_path, files, others, lookup, '')
}

// resolve_with_bun_inputs is resolve_with_bun; with `inputs_path`, the resolver writes there what
// the resolution read (see eslint_resolver).
fn resolve_with_bun_inputs(config_path string, files []string, others []OtherFiles, lookup bool, inputs_path string) !Resolution {
	bun := os.find_abs_path_of_executable('bun') or {
		return error('reading ${config_path} needs `bun` in PATH: an ESLint configuration is JavaScript, and ESLint itself resolves it. Without bun, pass a resolved JSON (see --print-config)')
	}
	list_path := os.join_path(os.temp_dir(), 'veslint-files-${os.getpid()}.json')
	mut request := {
		'files': files
		'rules': rules.names
	}
	if others.len > 0 {
		request['others'] = [others.map(directory_prefix(it.dir) + '\0' + it.names.join('\0')).join('\0\0')]
		mut roots := []string{}
		for group in others {
			if group.root !in roots {
				roots << group.root
			}
		}
		request['roots'] = roots.map(os.abs_path(it))
		if lookup {
			mut lookups := FlatConfigs{}
			request['apart'] = lookups.apart(files, others)
		} else if files.len == 0 {
			// Any of them loads the configuration.
			request['apart'] = [directory_prefix(others[0].dir) + others[0].names[0]]
		}
	}
	os.write_file(list_path, json2.encode(request)) or {
		return error('cannot write ${list_path}: ${err.msg()}')
	}
	defer {
		os.rm(list_path) or {}
	}
	// The script goes in through the standard input: it does not fit in a command line of Windows, which
	// has 32,767 characters. Its modules are resolved from the directory bun runs in, as with `-e`.
	script_path := os.join_path(os.temp_dir(), 'veslint-resolver-${os.getpid()}.mjs')
	os.write_file(script_path, eslint_resolver) or {
		return error('cannot write ${script_path}: ${err.msg()}')
	}
	defer {
		os.rm(script_path) or {}
	}
	mut process := os.new_process(bun)
	eslint_dir := os.getenv_opt('VESLINT_ESLINT_DIR') or { os.dir(config_path) }
	process.set_args(['--cwd=${os.abs_path(eslint_dir)}', '-', os.getwd(), config_path, list_path,
		if lookup { 'lookup' } else { 'config' }, inputs_path])
	process.set_stdin_path(script_path)
	process.set_redirect_stdio()
	process.run()
	output := process.stdout_slurp()
	errors := process.stderr_slurp()
	process.wait()
	code := process.code
	process.close()
	if code != 0 || output == '' {
		return error('ESLint could not resolve ${config_path} (bun exited with code ${code}):\n${errors.trim_space()}')
	}
	return split_resolution(output)
}

// loaded_from_resolved reads the resolved JSON: `configs` (each with `rules`, `linterOptions` and
// `languageOptions`),
// `files` (each with its `path` and either the index of its `config`, with, for a .svelte file,
// `svelteConfigRunes` when the resolver called a runes function for it, or ESLint's `message` for
// a file it does not lint) and `pluginRules`. A relative `path` is relative to `base_dir`, the
// directory of the configuration or of the saved JSON. The configuration of .css files has `css`, the
// name of the plugin of @eslint/css in it, and a file in another language has the name of its
// `language` and no configuration (css_files.v). A saved JSON has the rules of the plugins that veslint
// does not have in `absentRules` (printed_configuration).
fn loaded_from_resolved(text string, path string, base_dir string, files []string, others []OtherFiles) !LoadedConfig {
	root := json2.decode[json2.Any](text) or {
		return error('${path}: the resolved configuration is not valid JSON (${err.msg()})')
	}
	if root !is map[string]json2.Any {
		return error('${path}: the resolved configuration must be an object')
	}
	object := root.as_map()
	// ESLint did not take the configuration: its own words.
	if message := object['error'] {
		return error('${path}: ${message.str()}')
	}
	mut configs := []ConfigEntry{}
	for item in (object['configs'] or { json2.Any([]json2.Any{}) }).as_array() {
		config := item.as_map()
		if plugin := config['css'] {
			configs << css_config_entry(config, path, plugin.str(), true)!
			continue
		}
		section := (config['rules'] or { json2.Any(map[string]json2.Any{}) }).as_map()
		linter := (config['linterOptions'] or { json2.Any(map[string]json2.Any{}) }).as_map()
		typing := type_options(config, base_dir, .none)
		configs << ConfigEntry{
			types:                 typing.types
			tsconfig_root:         typing.root
			allow_default_project: typing.allow_default_project
			default_project:       typing.default_project
			default_project_limit: typing.default_project_limit
			language:              language_options(config)
			project_programs:      uses_project_programs(config)
			service_program_root:  single_run_program_root(config, base_dir)
			service_problem:       typing.problem
			projects:              named_projects_of(config, base_dir)
			extra_extensions:      extra_extensions_of(config)
			setup:                 rule_setup(section, path)!
			// ESLint's default for a flat configuration is "warn".
			report_unused:         linter_severity(linter['reportUnusedDisableDirectives'] or {
				json2.Any(i64(1))
			})
			no_inline_config:      (linter['noInlineConfig'] or { json2.Any(false) }).bool()
			report_unused_inline:  linter_severity(linter['reportUnusedInlineConfigs'] or {
				json2.Any(i64(0))
			})
			all_rules:             section
			settings:              config_settings(config)
		}
	}
	mut by_path := map[string]json2.Any{}
	for item in (object['files'] or { json2.Any([]json2.Any{}) }).as_array() {
		entry := item.as_map()
		file_path := (entry['path'] or { json2.Any('') }).str()
		by_path[os.abs_path(if os.is_abs_path(file_path) {
			file_path
		} else {
			os.join_path(base_dir, file_path)
		})] = item
	}
	mut file_config := map[string]int{}
	mut file_notes := map[string]string{}
	mut file_runes := map[string]json2.Any{}
	mut unlinted := Unlinted{}
	mut all := files.map(FilePath{ path: it, abs: os.abs_path(it) })
	if others.len > 0 && (configs.any(it.css.plugin != '')
		|| by_path.values().any('language' in it.as_map())) {
		all << resolved_others(by_path.keys(), all, others)
	}
	mut found := []FilePath{}
	for i, given in all {
		file, abs := given.path, given.abs
		item := by_path[abs] or {
			return error('${path}: ${file} is not in the resolved configuration (its relative paths start at ${base_dir}); print it again with --print-config and save it inside the project')
		}
		entry := item.as_map()
		if message := entry['message'] {
			file_notes[abs] = message.str()
			continue
		}
		if language := entry['language'] {
			if language.str() == 'js/js' && !rules.is_css_path(file) {
				return error('${file}: ${only_typescript}')
			}
			unlinted.add_language(given, language.str())
			continue
		}
		index := (entry['config'] or { json2.Any(i64(-1)) }).int()
		if index < 0 || index >= configs.len {
			return error('${path}: ${file} has no configuration in the resolved configuration')
		}
		if configs[index].css_problem != '' {
			unlinted.add_syntax(given, configs[index].css_problem)
			continue
		}
		file_config[abs] = index
		if i >= files.len {
			found << given
		}
		if runes := entry['svelteConfigRunes'] {
			file_runes[abs] = runes
		}
	}
	default_project := share_project_service(mut configs, all.map(it.abs), file_config)
	return LoadedConfig{
		configs:           configs
		file_config:       file_config
		file_notes:        file_notes
		file_runes:        file_runes
		default_project:   default_project
		plugin_rules:      (object['pluginRules'] or { json2.Any([]json2.Any{}) }).as_array().map(it.str())
		strict_plugins:    'pluginRules' in object
		typescript_eslint: (object['typescriptEslint'] or { json2.Any(true) }).bool()
		rule_defaults:     (object['ruleDefaults'] or { json2.Any(map[string]json2.Any{}) }).as_map()
		absent_rules:      rules.absent_rules_of(object['absentRules'] or { json2.Any(json2.null) })
		resolved:          portable_resolved(object, base_dir)
		others:            found
		unlinted:          unlinted.files
		notices:           unlinted.notices
	}
}

// resolved_others are the ones of `others` among the files of a resolution, `paths` (absolute), without
// the ones of `files`, in the order of their paths.
fn resolved_others(paths []string, files []FilePath, others []OtherFiles) []FilePath {
	mut given := map[string]bool{}
	for file in files {
		given[file.abs] = true
	}
	mut names := map[string][]string{} // the ones of each directory (absolute path)
	for path in paths {
		if path !in given {
			names[os.dir(path)] << os.file_name(path)
		}
	}
	mut out := []FilePath{}
	if names.len == 0 {
		return out
	}
	for group in others {
		wanted := names[os.abs_path(group.dir)] or { continue }
		out << group.matching(['']).filter(os.file_name(it.path) in wanted)
	}
	out.sort(a.path < b.path)
	return out
}

// portable_resolved is the resolved JSON with the paths of the files relative to `base_dir`, so
// a saved copy next to the configuration works wherever the project is.
fn portable_resolved(object map[string]json2.Any, base_dir string) string {
	mut out := map[string]json2.Any{}
	for key, value in object {
		if key != 'absentRules' {
			out[key] = value
		}
	}
	// The tsconfig files of `parserOptions.project`, relative to `base_dir` too.
	mut configs := []json2.Any{}
	for item in (object['configs'] or { json2.Any([]json2.Any{}) }).as_array() {
		configs << portable_projects(item, base_dir)
	}
	if 'configs' in object {
		out['configs'] = json2.Any(configs)
	}
	mut files := []json2.Any{}
	for item in (object['files'] or { json2.Any([]json2.Any{}) }).as_array() {
		mut entry := item.as_map().clone()
		file_path := (entry['path'] or { json2.Any('') }).str()
		if file_path.starts_with(base_dir + os.path_separator) {
			entry['path'] = json2.Any(portable_relative(file_path[base_dir.len + 1..]))
		}
		files << json2.Any(entry)
	}
	out['files'] = json2.Any(files)
	return encode_ordered(json2.Any(out))
}

// portable_relative writes a relative path with `/`, as on Linux, so that the same configuration
// gives the same JSON on Windows, which reads `/` back too.
fn portable_relative(path string) string {
	$if windows {
		return path.replace('\\', '/')
	}
	return path
}

// portable_projects is a configuration of the resolved JSON with the paths of
// `languageOptions.parserOptions.project` relative to `base_dir`.
fn portable_projects(config json2.Any, base_dir string) json2.Any {
	if config !is map[string]json2.Any {
		return config
	}
	language := config.as_map()['languageOptions'] or { return config }
	if language !is map[string]json2.Any {
		return config
	}
	parser := language.as_map()['parserOptions'] or { return config }
	if parser !is map[string]json2.Any {
		return config
	}
	mut new_parser := parser.as_map().clone()
	// The tsconfigRootDir the resolver adds for the project service, relative too.
	if root := new_parser['tsconfigRootDir'] {
		if root is string {
			if root == base_dir {
				new_parser['tsconfigRootDir'] = json2.Any('.')
			} else if root.starts_with(base_dir + os.path_separator) {
				new_parser['tsconfigRootDir'] = json2.Any(portable_relative(root[base_dir.len + 1..]))
			}
		}
	}
	project := new_parser['project'] or { json2.Any(json2.null) }
	if project !is []json2.Any {
		if 'tsconfigRootDir' !in new_parser {
			return config
		}
		mut new_language := language.as_map().clone()
		new_language['parserOptions'] = json2.Any(new_parser)
		mut new_config := config.as_map().clone()
		new_config['languageOptions'] = json2.Any(new_language)
		return json2.Any(new_config)
	}
	mut paths := []json2.Any{}
	for item in project.as_array() {
		path := item.str()
		paths << json2.Any(if path.starts_with(base_dir + os.path_separator) {
			portable_relative(path[base_dir.len + 1..])
		} else {
			path
		})
	}
	new_parser['project'] = json2.Any(paths)
	mut new_language := language.as_map().clone()
	new_language['parserOptions'] = json2.Any(new_parser)
	mut new_config := config.as_map().clone()
	new_config['languageOptions'] = json2.Any(new_language)
	return json2.Any(new_config)
}

// encode_ordered writes a JSON value with the keys of its objects in their own order, which
// json2.encode sorts: the order of `languageOptions.globals` is the order ESLint declares the
// globals of a file in.
fn encode_ordered(value json2.Any) string {
	return match value {
		map[string]json2.Any {
			mut parts := []string{cap: value.len}
			for key, item in value {
				parts << json2.encode(key) + ':' + encode_ordered(item)
			}
			'{' + parts.join(',') + '}'
		}
		[]json2.Any {
			'[' + value.map(encode_ordered(it)).join(',') + ']'
		}
		else {
			value.json_str()
		}
	}
}

// linter_severity reads a severity of linterOptions: a number, a name, or a boolean (true = warn).
fn linter_severity(value json2.Any) int {
	return match value.json_str() {
		'0', '"off"', 'false' { 0 }
		'2', '"error"' { 2 }
		else { 1 }
	}
}

// only_rule_config is `loaded` for `--rule rule`: of the rules of each configuration, that one
// alone, with its severity and options there; on, with the options the configuration gives it
// when it turns it off (or with its default ones), when the configuration does not run it.
fn only_rule_config(loaded LoadedConfig, rule string) LoadedConfig {
	mut configs := []ConfigEntry{cap: loaded.configs.len}
	for entry in loaded.configs {
		css := entry.css.plugin != ''
		if (css && !rules.uncss_is_rule(rule)) || (!css && rules.uncss_is_only_rule(rule)) {
			// The configuration of files the rule is not for.
			configs << ConfigEntry{
				...entry
				setup: RuleSetup{}
			}
			continue
		}
		mut chosen := entry.setup.rules.filter(it.name == rule)
		if chosen.len == 0 {
			chosen = [
				RuleConfig{
					name:    rule
					error:   true
					options: entry.setup.base_options[rule] or { rules.decoded_default_options(rule) }
				},
			]
		}
		configs << ConfigEntry{
			...entry
			setup: RuleSetup{
				rules:        chosen
				base_options: entry.setup.base_options
				off_problems: entry.setup.off_problems
			}
		}
	}
	if configs.all(it.setup.rules.len == 0) {
		// Every file is one the configuration does not lint: their notes say so.
		configs << ConfigEntry{
			setup: RuleSetup{
				rules: [RuleConfig{
					name:    rule
					error:   true
					options: rules.decoded_default_options(rule)
				}]
			}
		}
	}
	return LoadedConfig{
		...loaded
		configs:   configs
		only_rule: rule
	}
}

// resolver_warning names the first resolver of `import-x/resolver-next` or `import-x/resolver` that is
// JavaScript veslint does not run, for the configurations with a rule that needs it.
fn (c &LoadedConfig) resolver_warning(mut modules importx.Modules) string {
	for index, entry in c.configs {
		mut file := os.join_path(os.getwd(), 'file.ts')
		for path, i in c.file_config {
			if i == index {
				file = path
				break
			}
		}
		name := rules.unsupported_resolver(mut modules, entry.setup.rules.map(it.name), entry.settings, file)
		if name != '' {
			return 'warning: veslint does not run the resolver `${name}` of the `import-x/` settings (it has the one of eslint-plugin-import-x and the published ones that run no other tool): the rules of eslint-plugin-import-x that find modules tell nothing there'
		}
	}
	return ''
}
