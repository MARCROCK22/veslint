// Generates npm/veslint/schema.json: the JSON schema of the JSON configurations with a `rules`
// section (`"$schema": "./node_modules/@marcrock22/veslint/schema.json"`), for editors to complete
// and check them. Each ported rule has its severity and its options, with the schema ESLint
// validates them with (as rules/rule_schemas.v has it, tools/gen_rule_schemas.mjs), and the
// description and the address of its documentation. The rest is what eslint_config.v and
// rules/scope.v read of such a file.
// Dev-time only: run `node tools/gen_config_schema.mjs` after tools/gen_rule_schemas.mjs, or when a
// rule is added. tests/config_schema_check.mjs checks the result.
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';
import { portedRules, seyfertPlugin, unicornPlugin, stylisticPlugin, perfectionistPlugin, marcrockPlugin, promisePlugin, regexpPlugin, vuePlugin, sveltePlugin, cssPlugin, eslintCommentsPlugin, pluginOf, jsonInfinity } from './rule_schema_support.mjs';
import { importX } from '../tests/rules/import_x_plugin.mjs';
import { reactPlugins } from '../tests/rules/react_plugins.mjs';

const root = path.resolve(import.meta.dirname, '..');
const modules = path.join(root, 'build/eval/spider-byte/node_modules');
const require = createRequire(path.join(root, 'build/eval/spider-byte/package.json'));
const { builtinRules } = require('eslint/use-at-your-own-risk');
const { Config } = require(path.join(modules, 'eslint/lib/config/config.js'));
const plugins = { '': { rules: Object.fromEntries(builtinRules) }, '@typescript-eslint': require('@typescript-eslint/eslint-plugin'), seyfert: seyfertPlugin(root), unicorn: unicornPlugin(root), '@stylistic': stylisticPlugin(root), perfectionist: await perfectionistPlugin(root), marcrock: await marcrockPlugin(root), promise: promisePlugin(root), regexp: regexpPlugin(root), vue: vuePlugin(root), svelte: sveltePlugin(root), css: await cssPlugin(root), '@eslint-community/eslint-comments': eslintCommentsPlugin(root), 'import-x': importX, ...reactPlugins };

const severity = { $ref: '#/definitions/severity' };

// withReferencesTo is `schema` with its `$ref`s, which point into the schema of the options of the
// rule, pointing into that schema at `place`.
function withReferencesTo(place, schema) {
  if (Array.isArray(schema)) return schema.map(item => withReferencesTo(place, item));
  if (typeof schema !== 'object' || schema === null) return schema;
  return Object.fromEntries(Object.entries(schema).map(([key, value]) =>
    [key, key === '$ref' && typeof value === 'string' ? place + value.slice(1) : withReferencesTo(place, value)]));
}

// asDraft7 writes the limits of draft 4 (`minimum: 0, exclusiveMinimum: true`), which ESLint's ajv
// takes too, as draft 7 has them (`exclusiveMinimum: 0`).
function asDraft7(schema) {
  if (Array.isArray(schema)) return schema.map(asDraft7);
  if (typeof schema !== 'object' || schema === null) return schema;
  const out = { ...schema };
  for (const [limit, exclusive] of [['minimum', 'exclusiveMinimum'], ['maximum', 'exclusiveMaximum']]) {
    if (typeof out[exclusive] !== 'boolean') continue;
    if (out[exclusive]) {
      out[exclusive] = out[limit];
      delete out[limit];
    } else {
      delete out[exclusive];
    }
  }
  return Object.fromEntries(Object.entries(out).map(([key, value]) => [key, asDraft7(value)]));
}

// withDefaultsInIf makes an `if` on the options of an object fail without the options whose default
// it does not take: ESLint's ajv puts the defaults in first, an editor does not.
function withDefaultsInIf(schema) {
  if (Array.isArray(schema)) return schema.map(withDefaultsInIf);
  if (typeof schema !== 'object' || schema === null) return schema;
  const out = Object.fromEntries(Object.entries(schema).map(([key, value]) => [key, withDefaultsInIf(value)]));
  if (out.if?.properties) {
    const needed = Object.entries(out.if.properties).filter(([name, test]) => {
      const initial = out.properties?.[name]?.default;
      return initial !== undefined && 'const' in test && JSON.stringify(test.const) !== JSON.stringify(initial);
    }).map(([name]) => name);
    if (needed.length > 0) out.if = { ...out.if, required: [...new Set([...out.if.required ?? [], ...needed])] };
  }
  return out;
}

// afterSeverity is the schema of `[severity, ...options]` for the schema of `options`, always one of
// a list; `resolve` gives the target of a `$ref`.
function afterSeverity(schema, resolve) {
  if (schema.$ref) return afterSeverity(resolve(schema.$ref), resolve);
  const { items, minItems = 0, maxItems, uniqueItems, definitions, $defs, default: _, ...rest } = schema;
  const out = { type: 'array', items: [severity], minItems: minItems + 1 };
  for (const [key, value] of Object.entries(rest)) {
    if (key === 'type' && value === 'array') continue;
    if (key === 'anyOf' || key === 'oneOf' || key === 'allOf') out[key] = value.map(sub => afterSeverity(sub, resolve));
    else if (key === 'additionalItems') out[key] = value;
    else throw new Error(`the schema of a list of options with \`${key}\` is not supported`);
  }
  if (Array.isArray(items)) out.items = [severity, ...items];
  else if (items !== undefined) out.additionalItems = items;
  if (uniqueItems) out.uniqueItems = true;
  if (maxItems !== undefined) {
    out.maxItems = maxItems + 1;
  } else if (Array.isArray(items) && items.length === 0) {
    out.maxItems = 1;
  }
  return out;
}

// smallBaseline is the schema of css/use-baseline without what repeats in it, and without the current
// year, the highest `available`: most properties take the same values, the keywords of all of them.
function smallBaseline(schema) {
  const { maximum, ...year } = schema.items[0].properties.available.anyOf[1];
  const { allowPropertyValues, ...rest } = schema.items[0].properties;
  const lists = Object.entries(allowPropertyValues.properties);
  const keywords = lists.map(([, list]) => list).reduce((a, b) => (a.items.enum.length <= b.items.enum.length ? a : b));
  const values = Object.fromEntries(lists.map(([property, list]) =>
    [property, JSON.stringify(list) === JSON.stringify(keywords) ? { $ref: '#/definitions/keywords' } : list]));
  return {
    ...schema,
    items: [{ $ref: '#/definitions/options' }],
    definitions: {
      keywords,
      options: {
        ...schema.items[0],
        properties: { ...rest, available: { anyOf: [rest.available.anyOf[0], year] }, allowPropertyValues: { ...allowPropertyValues, properties: values } },
      },
    },
  };
}

const definitions = {
  severity: { description: 'Off ("off", 0), a warning ("warn", 1) or an error ("error", 2).', enum: ['off', 'warn', 'error', 0, 1, 2] },
  off: { anyOf: [{ enum: ['off', 0] }, { type: 'array', items: [{ enum: ['off', 0] }], minItems: 1 }] },
};
const rules = {};
for (const id of portedRules(root)) {
  const [, owner, name] = pluginOf(id, plugins);
  const rule = owner.rules[name];
  let options = withDefaultsInIf(asDraft7(Config.getRuleOptionsSchema(rule) ?? {}));
  if (id === 'css/use-baseline') options = smallBaseline(options);
  if (JSON.stringify(options).includes('"$ref":')) {
    // The schema of the options stays whole, for its references.
    const key = id.replace(/[^\w-]+/g, '-').replace(/^-/, '');
    options = withReferencesTo(`#/definitions/${key}`, options);
    definitions[key] = options;
  }
  const resolve = reference => reference.split('/').slice(2).reduce((at, step) => at[step.replace(/~1/g, '/').replace(/~0/g, '~')], definitions);
  const { description = '', url = '' } = rule.meta?.docs ?? {};
  const about = [description && description[0].toUpperCase() + description.slice(1).replace(/\.$/, '') + '.', url].filter(Boolean).join(' ');
  rules[id] = { ...(about && { description: about }), anyOf: [severity, afterSeverity(options, resolve)] };
}

const strings = { type: 'array', items: { type: 'string' } };
const parserOptions = {
  description: 'The options of typescript-eslint\'s parser veslint reads.',
  type: 'object',
  properties: {
    projectService: {
      description: 'Takes the types from the project of each file, as the editor does.',
      anyOf: [{ type: 'boolean' }, {
        type: 'object',
        properties: {
          allowDefaultProject: { ...strings, description: 'Globs of the files outside every project that are linted with the default project.' },
          defaultProject: { type: 'string', description: 'The tsconfig whose compiler options the default project has.' },
          maximumDefaultProjectFileMatchCount_THIS_WILL_SLOW_DOWN_LINTING: { type: 'number' },
        },
      }],
    },
    project: { description: 'The tsconfig files the types come from; true: the closest one to each file.', anyOf: [{ type: ['string', 'boolean', 'null'] }, strings] },
    tsconfigRootDir: { type: 'string', description: 'The directory the paths of `project` and `allowDefaultProject` start at.' },
    ecmaFeatures: { type: 'object', properties: { jsx: { type: 'boolean' }, globalReturn: { type: 'boolean' }, impliedStrict: { type: 'boolean' } } },
    sourceType: { enum: ['module', 'script', 'commonjs'] },
    lib: strings,
    jsxPragma: { type: ['string', 'null'] },
    jsxFragmentName: { type: ['string', 'null'] },
    isolatedDeclarations: { type: 'boolean' },
    extraFileExtensions: strings,
    disallowAutomaticSingleRunInference: { type: 'boolean' },
  },
};
const rulesSection = {
  description: 'The rules, each with its severity or with a list of its severity and its options.',
  type: 'object',
  properties: rules,
  // A rule veslint does not have is skipped, with a warning when it is on.
  additionalProperties: { $ref: '#/definitions/off', errorMessage: 'veslint does not have this rule.' },
};
// The sections that are for every file and for those of an element of `overrides`.
const sections = {
  language: { type: 'string', description: 'The language of the files, `css/css` for .css files and, in an element of `overrides`, for files of any other extension (`.pcss`, `.scss`). A configuration that turns on a rule that is for CSS alone (`css/...`, `unicorn/indent`, `unicorn/no-loss-of-precision`) needs none: the .css files have those rules and the ones of other plugins that ESLint runs on CSS, and the other files all but the ones for CSS alone.' },
  languageOptions: {
    type: 'object',
    properties: {
      ecmaVersion: { anyOf: [{ type: 'number' }, { const: 'latest' }] },
      sourceType: { enum: ['module', 'script', 'commonjs'] },
      globals: { description: 'The global variables: whether each one can be written.', type: 'object', additionalProperties: { enum: [true, false, 'true', 'false', 'writable', 'writeable', 'readonly', 'readable', 'off', null] } },
      parserOptions,
      tolerant: { type: 'boolean', description: 'For .css files: a syntax error the parser recovers from is not reported.' },
      customSyntax: { type: 'object', description: 'For CSS files: what @eslint/css adds to the syntax of CSS (properties, types, at-rules, units), as data.' },
    },
  },
  linterOptions: {
    type: 'object',
    properties: {
      noInlineConfig: { type: 'boolean', description: 'Comments neither turn rules off nor configure them.' },
      reportUnusedDisableDirectives: { description: 'The severity of an `eslint-disable` comment that does nothing (a warning by default).', anyOf: [{ type: 'boolean' }, severity] },
      reportUnusedInlineConfigs: { description: 'The severity of a configuration comment that changes nothing (off by default).', ...severity },
    },
    additionalProperties: false,
  },
  settings: { description: 'The shared settings rules read.', type: 'object' },
};
const schema = {
  $schema: 'http://json-schema.org/draft-07/schema#',
  title: 'veslint',
  description: 'A JSON configuration of veslint (`veslint --config <file>.json`).',
  type: 'object',
  required: ['rules'],
  properties: {
    $schema: { type: 'string' },
    rules: rulesSection,
    ignores: { ...strings, description: 'The files that are not linted: patterns as in the `ignores` of an ESLint configuration (`dist/`, `**/*.gen.ts`, `!dist/keep.ts`), relative to the folder of this file.' },
    overrides: {
      description: 'Sections for some files, merged over those of every file, in order, as the objects of an ESLint configuration are: a severity alone keeps the options of the rule.',
      type: 'array',
      items: {
        type: 'object',
        properties: {
          name: { type: 'string' },
          files: { description: 'The files: patterns as in the `files` of an ESLint configuration (`**/*.test.ts`, `src/**`), relative to the folder of this file; a list of patterns inside the list is for the files that match all of them.', type: 'array', minItems: 1, items: { anyOf: [{ type: 'string' }, strings] } },
          ignores: { ...strings, description: 'The files of `files` these sections are not for.' },
          rules: { $ref: '#/properties/rules' },
          ...sections,
        },
        additionalProperties: false,
      },
    },
    ...sections,
    // What else the output of `eslint --print-config` has.
    plugins: { ...strings, description: 'The plugins of the configuration, as `eslint --print-config` lists them.' },
    processor: {},
  },
  additionalProperties: false,
  definitions,
};

// One rule a line: a change in it should read as the rules that changed.
const mark = '@@rules@@';
const compact = value => JSON.stringify(value, jsonInfinity);
const text = compact({ ...schema, properties: { ...schema.properties, rules: { ...schema.properties.rules, properties: mark } } })
  .replace(`"${mark}"`, () => `{\n${Object.entries(rules).map(([id, rule]) => `${JSON.stringify(id)}:${compact(rule)}`).join(',\n')}\n}`);
const file = path.join(root, 'npm/veslint/schema.json');
fs.writeFileSync(file, text + '\n');
console.log(`${Object.keys(rules).length} rules, ${(fs.statSync(file).size / 1024).toFixed(0)} KiB`);
