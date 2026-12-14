// Stands in for the test framework of the React plugins while tools/gen_upstream_cases.mjs loads
// their test files: ESLint's RuleTester (`run` records the cases), the helpers of eslint-plugin-react
// and eslint-plugin-jsx-a11y that multiply each case by parser (`parsers`), and tape.
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';

export const recorded = (globalThis.__veslintRecorded ??= []);

export class RuleTester {
  constructor(config = {}) {
    this.config = config;
  }

  run(name, rule, tests) {
    recorded.push({ name, rule, config: this.config, tests, messages: rule?.meta?.messages ?? {} });
  }

  static only(item) {
    return typeof item === 'string' ? { code: item, only: true } : { ...item, only: true };
  }

  static setDefaultConfig() {}
}

// tests/helpers/parsers.js of eslint-plugin-react (and __tests__/__util__/helpers/parsers.js of
// eslint-plugin-jsx-a11y): upstream, `all` gives each case once per parser that reads it (ESLint's
// default, babel-eslint, @babel/eslint-parser, the old and the new parser of typescript-eslint), as
// its `features` say, with a comment after its code. Here each case stays once and as it is written,
// with its features: it is linted with typescript-eslint's parser alone, and the generator sees
// whether that parser reads it. The parsers are named by their package.
export const parsers = {
  BABEL_ESLINT: 'babel-eslint',
  '@BABEL_ESLINT': '@babel/eslint-parser',
  TYPESCRIPT_ESLINT: 'typescript-eslint-parser',
  '@TYPESCRIPT_ESLINT': '@typescript-eslint/parser',
  skipDueToMultiErrorSorting: false,
  // The real one, with typescript-eslint's parser after 4.1.
  disableNewTS: test => ({ ...test, features: [].concat(test.features ?? [], 'no-ts-new') }),
  babelParserOptions: test => ({ ...test.parserOptions }),
  all: tests =>
    tests.flat(Infinity).map(test => {
      const object = typeof test === 'string' ? { code: test } : { ...test };
      const features = [].concat(object.features ?? [], object.parser ? `parser: ${object.parser}` : []);
      delete object.parser;
      if (features.length) object.features = features;
      else delete object.features;
      return object;
    }),
};

const ROOT = path.resolve(import.meta.dirname, '../..');
const requirePackage = createRequire(path.join(ROOT, 'build/upstream/react-plugins/package.json'));

// The published plugins of build/upstream/react-plugins, whose rules the tests run: the source of a
// rule in the clones (lib/rules of eslint-plugin-react, src of the other two) is the same.
export const publishedPlugin = namespace => requirePackage(`eslint-plugin-${namespace}`);
// A rule of ESLint core, as the helper getESLintCoreRule of the tests gives it.
export const coreRule = name => requirePackage('eslint/use-at-your-own-risk').builtinRules.get(name);

// What a module of a test file gives in place of the real one, or undefined: by its name, or by its
// path in the clone without the extension.
function standIn(id, namespace) {
  const parser = /^(?:babel-eslint|@babel\/eslint-parser|hermes-eslint|typescript-eslint-parser|@typescript-eslint\/parser(?:-v\d)?)$/;
  if (id === 'eslint' || /^eslint-v\d$/.test(id)) return { RuleTester };
  if (id === 'tape') return Object.assign(() => {}, { default: () => {} });
  // The helper of eslint-plugin-react's tests chooses cases by the version of babel-eslint: its last one.
  if (id === 'babel-eslint/package.json') return { version: '10.1.0' };
  if (parser.test(id)) return { veslintParser: id };
  if (id === 'eslint-plugin-react-hooks') return { default: publishedPlugin(namespace) };
  if (!path.isAbsolute(id)) return undefined;
  const file = id.split(path.sep).join('/');
  if (/\/react-plugin\/tests\/helpers\/parsers$/.test(file)) return parsers;
  if (/\/jsx-a11y\/__tests__\/__util__\/helpers\/parsers$/.test(file)) return { __esModule: true, default: parsers };
  // Flow code: the same function without its types.
  if (/\/jsx-a11y\/__tests__\/__util__\/ruleOptionsMapperFactory$/.test(file)) return { __esModule: true, default: ruleOptionsMapperFactory };
  const source = /\/(?:react-plugin\/(lib)|jsx-a11y\/(src))\/(.+)$/.exec(file);
  if (source) {
    const module = requirePackage(`eslint-plugin-${namespace}/lib/${source[3]}`);
    return source[2] ? { __esModule: true, ...module, default: module } : module;
  }
  return undefined;
}

// __tests__/__util__/ruleOptionsMapperFactory.js of eslint-plugin-jsx-a11y: the options of every case
// of a list merged with the ones given into one object.
function ruleOptionsMapperFactory(ruleOptions = []) {
  return ({ code, errors, options, parserOptions, settings, features }) => ({
    code,
    errors,
    options: [Object.fromEntries((options || []).concat(ruleOptions).flatMap(item => Object.entries(item)))],
    parserOptions,
    settings,
    ...(features ? { features } : {}),
  });
}

// loadTestFile runs a test file of a React plugin (CommonJS, or ES modules turned into it by `ts`,
// TypeScript) with the packages of build/upstream/react-plugins and the stand-ins above: the RuleTester
// records its cases. The clones are not written.
export function loadTestFile(testFile, namespace, ts) {
  const modules = new Map();
  const load = file => {
    if (modules.has(file)) return modules.get(file).exports;
    const module = { exports: {} };
    modules.set(file, module);
    const text = fs.readFileSync(file, 'utf8');
    if (file.endsWith('.json')) {
      module.exports = JSON.parse(text);
      return module.exports;
    }
    const code = /^(?:import|export) /mu.test(text)
      ? ts.transpileModule(text, { compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2022, esModuleInterop: true } }).outputText
      : text;
    const requireFrom = id => {
      const target = id.startsWith('.') ? path.resolve(path.dirname(file), id) : id;
      const stub = standIn(target, namespace);
      if (stub !== undefined) return stub;
      if (!path.isAbsolute(target)) return requirePackage(target);
      return load([target, `${target}.js`, path.join(target, 'index.js')].find(f => fs.existsSync(f) && fs.statSync(f).isFile()));
    };
    requireFrom.resolve = id => id;
    new Function('exports', 'require', 'module', '__filename', '__dirname', code)(module.exports, requireFrom, module, file, path.dirname(file));
    return module.exports;
  };
  load(testFile);
}

// mergeRuns: the runs of a test file of eslint-plugin-react-hooks (one per version of ESLint and
// parser: Babel's, Hermes', several of typescript-eslint) as one, with each case once: those of the
// last run with typescript-eslint's parser, and then those only other runs have (Flow's syntax, or an
// older parser), whose `features` say so.
export function mergeRuns(runs, name) {
  const parserOf = run => run.name.replace(/^.*parser: /u, '');
  const main = runs.findLast(run => parserOf(run).startsWith('@typescript-eslint/'));
  const merged = { name, rule: main.rule, config: { languageOptions: { ...main.config.languageOptions } }, tests: {}, messages: main.messages };
  delete merged.config.languageOptions.parser;
  for (const kind of ['valid', 'invalid']) {
    const seen = new Set(main.tests[kind]);
    merged.tests[kind] = [...main.tests[kind]];
    for (const run of runs) {
      for (const test of run.tests[kind]) {
        if (seen.has(test)) continue;
        seen.add(test);
        merged.tests[kind].push({ ...test, features: [parserOf(run)] });
      }
    }
  }
  return [merged];
}
