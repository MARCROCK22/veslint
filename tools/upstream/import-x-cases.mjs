// node tools/upstream/import-x-cases.mjs WORK rule...: the cases of the tests of eslint-plugin-import-x
// v4.20.1 (test/rules/<rule>*.spec.ts) for tools/gen_upstream_cases.mjs, which runs it and writes
// them. WORK is the directory tests/upstream/import-x/setup.sh makes. Prints a JSON object: the cases
// of each rule, the messages of the rule and the test files.
//
// A test file runs with stand-ins for the test framework: the RuleTester of typescript-eslint records
// its cases, jest does nothing, and a parser is only its name. It imports the published plugin. Each
// case is kept once, with the rule of its test, as a file of WORK:
//
// - Its file is the one the test names (test/fixtures/foo.js without one) with the extension
//   TypeScript has for it: veslint does not lint JavaScript files. The modules it imports are as they
//   are.
// - WORK is written `<root>` in the texts (the tests give absolute paths), and the temporary
//   directories two tests make are those of WORK/tmp.
// - A resolver object is its interfaceVersion, its name and its options, and a regular expression of
//   an option or a setting its source and flags (tests/rules/import_x_plugin.mjs makes them again).
// - veslint cannot run a resolver that is JavaScript. A `resolve` of a test is replaced with the node
//   resolver and an alias for each module the code names, to the file that function gives; when ESLint
//   does not give what the test says with it, the case is skipped, as one with a resolver of a package
//   (webpack) is.
//
// What a case expects is what its test says when ESLint gives it here, with typescript-eslint's parser
// and that name. Otherwise (a test written for another parser, or whose file was JavaScript) it is
// what ESLint gives, with `expectation: "eslint"`. A code that parser rejects is skipped.
//
// It is a program of its own, run by node: in bun, eslint-import-resolver-typescript takes bun's
// modules as built in.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { createRequire } from 'node:module';
import { check, fixPasses } from '../../tests/rules/upstream_expect.mjs';
import { directoryOf, importX, resetUnusedModules, reviveOptions, reviveSettings } from '../../tests/rules/import_x_plugin.mjs';

const ROOT = path.resolve(import.meta.dirname, '../..');
const REPO = path.join(ROOT, 'build/upstream/import-x-repo');
const PACKAGES = path.join(ROOT, 'build/upstream/import-x/node_modules');
const NM = path.join(ROOT, 'build/eval/spider-byte/node_modules');
const requirePackage = createRequire(path.join(PACKAGES, 'x.js'));
const requireDependency = createRequire(path.join(NM, 'x.js'));
const ts = requireDependency('typescript');
const tsParser = requireDependency('@typescript-eslint/parser');
const { Linter } = requireDependency('eslint');
const SourceCodeFixer = requireDependency(path.join(NM, 'eslint/lib/linter/source-code-fixer.js'));

const [workArg, ...rules] = process.argv.slice(2);
const WORK = fs.realpathSync(workArg);
const CWD = path.join(WORK, 'repo');
process.chdir(CWD);

const isObject = value => typeof value === 'object' && value !== null && !Array.isArray(value);
function deepMerge(a = {}, b = {}) {
  const out = { ...a };
  for (const [key, value] of Object.entries(b)) out[key] = isObject(value) && isObject(out[key]) ? deepMerge(out[key], value) : value;
  return out;
}

// The stand-ins.
let recorded = [];
let outsideRuns = 0;
let hidden = false;
const atEnd = [];
class RuleTester {
  constructor(config = {}) {
    this.config = config;
  }

  run(name, rule, tests) {
    recorded.push({ name, rule, config: this.config, tests, hidden });
  }
}
const describe = (_, body) => {
  const before = hidden;
  body();
  hidden = before;
};
describe.skip = () => {};
const it = () => void outsideRuns++;
it.skip = () => {};
const globals = { describe, it, test: it, beforeAll() {}, beforeEach() {}, afterEach() {}, afterAll: hook => atEnd.push(hook) };
// The parsers the tests give with their path are named by their package.
const PARSER = '@veslint-parser/';
// A resolver object as a case has it. Some tests resolve with one in a function of their own: it has
// `resolve`, which is not one of the keys that are written.
const resolverObject = name => options => {
  const object = { interfaceVersion: 3, name, options: options ?? null };
  const resolve = (id, file) => reviveSettings({ 'import-x/resolver-next': object })['import-x/resolver-next'].resolve(id, file);
  return Object.defineProperty(object, 'resolve', { value: resolve });
};
const createNodeResolver = resolverObject('eslint-plugin-import-x:node');
const createTypeScriptImportResolver = resolverObject('eslint-import-resolver-typescript');
// A resolver the plugin makes or the tests load: a function in its place marks a JavaScript one.
const cjsRequire = Object.assign(
  id => {
    if (id.startsWith(PARSER)) return { meta: { name: id.slice(PARSER.length) } };
    if (id === 'eslint-import-resolver-typescript') return { createTypeScriptImportResolver };
    try {
      return requirePackage(id);
    } catch {
      return () => {};
    }
  },
  { resolve: id => (/^(?:espree|@babel\/eslint-parser|hermes-eslint|@typescript-eslint\/parser)$/.test(id) ? PARSER + id : id) },
);

function standIn(id) {
  if (id === '@typescript-eslint/rule-tester') return { RuleTester };
  if (id === 'eslint9') return { RuleTester };
  if (id === 'eslint8.56/use-at-your-own-risk') return { FlatRuleTester: RuleTester };
  if (id === '@jest/globals') return { jest: { setTimeout() {}, spyOn: () => ({ mockImplementation() {} }), restoreAllMocks() {} } };
  if (id === 'eslint-plugin-import-x') return { __esModule: true, ...importX, default: importX, cjsRequire, createNodeResolver };
  if (id === 'eslint-plugin-import-x/node-resolver') return { createNodeResolver };
  if (id === 'eslint-import-resolver-typescript') return { createTypeScriptImportResolver };
  if (id === 'eslint-plugin-import-x/utils') return requirePackage(path.join(PACKAGES, 'eslint-plugin-import-x/lib/utils/index.js'));
  if (id.startsWith('eslint-plugin-import-x/')) {
    const module = requirePackage(path.join(PACKAGES, 'eslint-plugin-import-x/lib', `${id.slice('eslint-plugin-import-x/'.length)}.js`));
    return { __esModule: true, ...module, default: module.default };
  }
  if (id.startsWith('node:') || ['fs', 'path', 'os'].includes(id)) return requireDependency(id);
  return undefined;
}
const modules = new Map();
function load(file) {
  const found = [file, file.replace(/\.js$/, '.ts'), `${file}.ts`, `${file}.js`].find(f => fs.existsSync(f) && fs.statSync(f).isFile());
  if (!found) throw new Error(`${file} not found`);
  if (found.endsWith('.json')) return JSON.parse(fs.readFileSync(found, 'utf8'));
  if (modules.has(found)) return modules.get(found).exports;
  const module = { exports: {} };
  modules.set(found, module);
  // The `require` some test files make is the one they get here.
  const text = fs
    .readFileSync(found, 'utf8')
    .replace(/^const require(?:: \w+)? = createRequire\(import\.meta\.url\)$/m, '')
    .replaceAll('import.meta.url', '__url');
  const { outputText } = ts.transpileModule(text, {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2022, esModuleInterop: true },
  });
  const require = id => (id.startsWith('.') ? load(path.resolve(path.dirname(found), id)) : (standIn(id) ?? cjsRequire(id)));
  require.resolve = id => (id.startsWith('.') ? path.resolve(path.dirname(found), id) : cjsRequire.resolve(id));
  // The tests run in the root of the repository: where they are is its place in WORK.
  const place = path.join(CWD, path.relative(REPO, found));
  const names = ['exports', 'require', 'module', '__url', '__filename', '__dirname', ...Object.keys(globals)];
  new Function(...names, outputText)(module.exports, require, module, `file://${place}`, place, path.dirname(place), ...Object.values(globals));
  // What hides the package.json files from the tests of a `describe` cannot be done for veslint.
  if (found.endsWith('test/utils.ts')) module.exports.hidePackageJsonFiles = () => void (hidden = true);
  return module.exports;
}

// A name without one (restricted-paths/client/a) gets it too.
const EXTENSIONS = { '': '.ts', '.js': '.ts', '.jsx': '.tsx', '.mjs': '.mts', '.cjs': '.cts' };

// Why a value cannot be given to veslint as JSON, or nothing.
function notPlain(value) {
  if (typeof value === 'function') return 'JavaScript';
  if (value instanceof RegExp) return `the regular expression ${value}`;
  if (Array.isArray(value)) return value.map(notPlain).find(Boolean);
  if (isObject(value)) return Object.values(value).map(notPlain).find(Boolean);
  return undefined;
}

// The resolvers `import-x/resolver` names, which are packages or files: those of veslint, or a name
// of nothing.
function customResolver(settings) {
  const given = settings['import-x/resolver-legacy'] ?? settings['import-x/resolver'];
  const names = (Array.isArray(given) ? given : [given]).flatMap(r => (typeof r === 'string' ? [r] : isObject(r) && !r.resolver ? Object.keys(r) : []));
  return names.find(name => !/^(?:eslint-import-resolver-)?(?:node|typescript)$/.test(name) && !name.startsWith('doesnt-exist'));
}

const writtenRegexps = value =>
  value instanceof RegExp
    ? { regexp: value.source, flags: value.flags }
    : Array.isArray(value)
      ? value.map(writtenRegexps)
      : isObject(value)
        ? Object.fromEntries(Object.entries(value).map(([key, v]) => [key, writtenRegexps(v)]))
        : value;

// The temporary directories the tests make are those of WORK/tmp.
function inWork(file) {
  const temporary = new RegExp(`^${fs.realpathSync(os.tmpdir())}/(no-relative-packages|no-relative-parent-imports)-[^/]+`);
  return file.replace(temporary, (_, name) => path.join(WORK, 'tmp', name));
}

// A file as a case has it: from WORK, or absolute when it is not there (/foo/bar/index.js).
const written = file => (file.startsWith(WORK + path.sep) ? path.relative(WORK, file) : file);

// The settings with the node resolver in place of the `resolve` functions of `import-x/resolver-next`,
// which are given every module the code names, or nothing.
function aliased(settings, code, file) {
  const next = settings['import-x/resolver-next'];
  const resolvers = Array.isArray(next) ? next : next ? [next] : [];
  if (!resolvers.some(r => Object.keys(r).includes('resolve'))) return undefined;
  const alias = {};
  for (const [, , name] of code.matchAll(/\b(?:from|import|require)\b\s*\(?\s*(['"])(.+?)\1/g)) {
    for (const resolver of resolvers) {
      const found = resolver.resolve?.(name, file);
      if (!found?.found) continue;
      if (found.path) alias[`${name}$`] = [inWork(found.path)];
      break;
    }
  }
  return { ...settings, 'import-x/resolver-next': [createNodeResolver({ alias })] };
}

const linters = {};

function normalize(run, raw, kind, rule) {
  const test = typeof raw === 'string' ? { code: raw } : raw;
  const handled = ['code', 'errors', 'output', 'options', 'settings', 'languageOptions', 'filename', 'name', 'only', 'skip'];
  const others = Object.keys(test).filter(key => !handled.includes(key));
  if (others.length) throw new Error(`${rule}: ${others.join(', ')} of a case is not handled`);
  const { parser: _1, ...runLanguage } = run.config.languageOptions ?? {};
  const { parser: _2, ...caseLanguage } = test.languageOptions ?? {};
  const { parserOptions = {}, ...languageOptions } = deepMerge(runLanguage, caseLanguage);
  const jsx = Boolean(parserOptions.ecmaFeatures?.jsx);
  const filename = inWork(path.resolve(CWD, test.filename ?? (jsx ? 'react.tsx' : 'file.ts')));
  const extension = path.extname(filename);
  const renamed = filename.slice(0, filename.length - extension.length) + (jsx && extension === '.js' ? '.tsx' : (EXTENSIONS[extension] ?? extension));
  const { tsconfigRootDir: _3, ...otherParserOptions } = parserOptions;
  const given = deepMerge(run.config.settings, test.settings);
  const aliases = aliased(given, test.code, filename);
  const settings = aliases ?? given;
  const out = { kind };
  if (test.name) out.name = test.name;
  out.code = test.code;
  if (test.options?.length) out.options = writtenRegexps(test.options);
  out.file = written(renamed);
  out.tsconfig = null;
  if (Object.keys(otherParserOptions).length) out.parserOptions = otherParserOptions;
  if (Object.keys(languageOptions).length) out.languageOptions = languageOptions;
  if (renamed !== filename) out.filename = written(filename);
  if (Object.keys(settings).length) out.settings = writtenRegexps(settings);
  if (kind === 'invalid') {
    out.errors = test.errors;
    if (test.output !== undefined) out.output = test.output;
  }
  const custom = customResolver(settings);
  const unwritable = notPlain({ options: out.options, settings: out.settings });
  if (test.skip) out.skip = 'skipped upstream';
  else if (run.hidden) out.skip = 'a test that hides every package.json from the file system';
  else if (!/\.[cm]?tsx?$/.test(renamed) || /^</.test(path.basename(renamed))) out.skip = extension ? `a ${extension} file: not TypeScript` : `the file name ${path.basename(filename)}`;
  else if (custom) out.skip = `the resolver ${custom}: JavaScript`;
  else if (unwritable) out.skip = `${unwritable} in its settings or options`;
  if (out.skip) {
    if (unwritable) {
      const plain = value => JSON.parse(JSON.stringify(value, (_, v) => (typeof v === 'function' ? '<function>' : v instanceof RegExp ? String(v) : v)));
      if (out.options) out.options = plain(out.options);
      if (out.settings) out.settings = plain(out.settings);
    }
    return out;
  }
  if (aliases) out.aliased = true;
  expectation(out, rule);
  if (aliases && out.expectation) {
    return { kind, code: test.code, file: out.file, tsconfig: null, skip: 'a resolver of the test: JavaScript' };
  }
  return out;
}

// The settings with the names of the parsers.
function namedParsers(settings = {}) {
  const parsers = settings['import-x/parsers'];
  if (!parsers) return settings;
  return { ...settings, 'import-x/parsers': Object.fromEntries(Object.entries(parsers).map(([id, extensions]) => [id.replace(PARSER, ''), extensions])) };
}

function expectation(out, rule) {
  // A text with `<root>` names it: no test has one.
  const file = path.resolve(WORK, out.file);
  const config = [
    {
      files: ['**/*.ts', '**/*.tsx', '**/*.mts', '**/*.cts'],
      languageOptions: {
        ...out.languageOptions,
        parser: tsParser,
        parserOptions: { ecmaVersion: out.languageOptions?.ecmaVersion ?? 'latest', sourceType: out.languageOptions?.sourceType ?? 'module', ...out.parserOptions },
      },
      linterOptions: { reportUnusedDisableDirectives: 1 },
      plugins: { 'import-x': importX },
      rules: { [`import-x/${rule}`]: ['error', ...reviveOptions(out.options ?? [])] },
      settings: reviveSettings(namedParsers(out.settings)),
    },
  ];
  const cwd = directoryOf(WORK, out.file);
  const linter = (linters[cwd] ??= new Linter({ configType: 'flat', cwd }));
  if (rule === 'no-unused-modules') resetUnusedModules();
  const messages = linter.verify(out.code, config, file);
  const fatal = messages.find(m => m.fatal);
  if (fatal) {
    out.skip = `typescript-eslint's parser: ${fatal.message.replace(/^Parsing error: /, '')}`;
    return;
  }
  if (messages.some(m => m.message.includes('Cannot find module'))) {
    out.skip = `the parser ${Object.keys(out.settings?.['import-x/parsers'] ?? {}).join(', ')}: JavaScript`;
    delete out.errors;
    return;
  }
  const outputs = fixPasses(linter, out.code, config, file, messages, 10);
  const problems = check(out, messages, outputs, importX.rules[rule].meta.messages ?? {}, false);
  if (process.env.EXPLAIN && problems.length) console.error(`${rule}: ${JSON.stringify(out.code)} ${out.file} ${problems.join(' | ')}`);
  if (!problems.length) return;
  out.expectation = 'eslint';
  out.kind = messages.length ? 'invalid' : 'valid';
  delete out.errors;
  delete out.output;
  if (!messages.length) return;
  out.errors = messages.map(m => {
    const error = { ...(m.messageId ? { messageId: m.messageId } : {}), message: m.message, line: m.line, column: m.column };
    if (m.endLine !== undefined) Object.assign(error, { endLine: m.endLine, endColumn: m.endColumn });
    if (m.suggestions?.length) {
      error.suggestions = m.suggestions.map(s => ({ ...(s.messageId ? { messageId: s.messageId } : {}), desc: s.desc, output: SourceCodeFixer.applyFixes(out.code, [s]).output }));
    }
    return error;
  });
  out.output = outputs.length > 1 ? outputs : (outputs[0] ?? null);
}

const result = {};
for (const rule of rules) {
  const directory = path.join(REPO, 'test/rules');
  const files = [`${rule}.spec.ts`, `${rule}-ts.spec.ts`].filter(name => fs.existsSync(path.join(directory, name)));
  const cases = [];
  const seen = new Map();
  let repeated = 0;
  outsideRuns = 0;
  for (const name of files) {
    recorded = [];
    modules.clear();
    load(path.join(directory, name));
    const stem = `import-x/${name.slice(0, -'.spec.ts'.length)}`;
    recorded.forEach((run, r) => {
      if (run.rule !== importX.rules[rule]) throw new Error(`${name} runs ${run.name}, another rule`);
      const prefix = recorded.length > 1 ? `${stem}/r${r + 1}` : stem;
      for (const kind of ['valid', 'invalid']) {
        run.tests[kind].forEach((test, i) => {
          const c = normalize(run, test, kind, rule);
          const key = JSON.stringify(c);
          if (seen.has(key)) {
            repeated++;
            return;
          }
          seen.set(key, true);
          cases.push({ id: `${prefix}/${kind[0]}${i}`, ...c });
        });
      }
    });
    // The temporary directories the test made.
    for (const hook of atEnd.splice(0)) hook();
  }
  result[rule] = { files: files.map(name => `test/rules/${name}`), messages: importX.rules[rule].meta.messages ?? {}, cases, repeated, outside: outsideRuns };
}
// Infinity (no-cycle's `maxDepth`) is the largest number, as in a configuration veslint reads.
const finite = (key, value) => (value === Infinity ? Number.MAX_VALUE : value);
process.stdout.write(JSON.stringify(result, finite).replaceAll(WORK, '<root>').replaceAll(PARSER, ''));
