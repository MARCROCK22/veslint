// Checks npm/veslint/schema.json (tools/gen_config_schema.mjs), the JSON schema of the JSON
// configurations, with the ajv of ESLint: it compiles, has the rules of rules/rules.v, and says of
// each option list of tests/rule_option_cases.json (tools/gen_rule_option_cases.mjs) and of each
// value of a rule what ESLint said of it.
import { createRequire } from 'node:module';
import fs from 'node:fs';
import path from 'node:path';
import { portedRules } from '../tools/rule_schema_support.mjs';

const root = path.resolve(import.meta.dirname, '..');
const require = createRequire(path.join(root, 'build/eval/spider-byte/node_modules/eslint/package.json'));
const Ajv = require('ajv');
const read = file => JSON.parse(fs.readFileSync(path.join(root, file), 'utf8'));
const schema = read('npm/veslint/schema.json');
const { rules, values, ruleDefaults } = read('tests/rule_option_cases.json');
let failures = 0;
const fail = message => {
  failures++;
  if (failures <= 20) console.error(message);
};

const ported = portedRules(root);
if (JSON.stringify(Object.keys(schema.properties.rules.properties)) !== JSON.stringify(ported)) {
  fail('npm/veslint/schema.json does not have the rules of rules/rules.v: run node tools/gen_config_schema.mjs');
}
// ESLint's own ajv is made so (lib/shared/ajv.js), but for useDefaults, which changes the options.
const ajv = new Ajv({ verbose: true, schemaId: 'auto', missingRefs: 'fail', unknownFormats: 'ignore' });
// Every error: otherwise ajv nests the code of each property in that of the one before, too deep for
// V8's parser with more than a thousand rules.
const valid = new Ajv({ verbose: true, schemaId: 'auto', missingRefs: 'fail', unknownFormats: 'ignore', allErrors: true }).compile(schema);

let checked = 0;
let merged = 0;
for (const { rule, core, cases } of rules) {
  const id = core || rule.includes('/') ? rule : `@typescript-eslint/${rule}`;
  // Each rule on its own: the whole schema is slow to run for every case.
  const ruleValid = ajv.compile({ definitions: schema.definitions, ...schema.properties.rules.properties[id] });
  for (const { options, config, severity = 2 } of cases) {
    checked++;
    if (severity === 0 || severity === 'off') continue;
    if (ruleValid([severity, ...options]) === (config === null)) continue;
    // ESLint validates the options over the default ones of the rule, which can complete them.
    if (config === null && ruleDefaults[id]) {
      merged++;
      continue;
    }
    fail(`${id}: ${JSON.stringify([severity, ...options])}: ESLint ${config === null ? 'takes it' : 'does not'}, the schema ${config === null ? 'does not' : 'does'}`);
  }
}
for (const { value, message } of values) {
  checked++;
  const id = '@typescript-eslint/no-floating-promises';
  if ([0, 'off'].includes(Array.isArray(value) ? value[0] : value)) continue;
  if (valid({ rules: { [id]: value } }) !== (message === null)) fail(`a rule with the value ${JSON.stringify(value)}: ESLint says ${message ?? 'nothing'}`);
}
for (const [config, wanted] of [
  [{ $schema: './node_modules/@marcrock22/veslint/schema.json', rules: {} }, true],
  [{ rules: { 'no-such-rule': 'off', 'no-such/rule': [0, { a: 1 }] } }, true],
  [{ rules: { 'no-such-rule': 'error' } }, false],
  [{ rules: { 'no-such-rule': ['warn'] } }, false],
  [{}, false],
  [{ rules: {}, ignores: ['dist/', '!dist/a.ts'] }, true],
  [{ rules: {}, overrides: [{ files: ['**/*.test.ts', ['src/**', '!**/a.ts']], ignores: ['x/**'], rules: { eqeqeq: ['warn', 'smart'] }, settings: {} }] }, true],
  [{ rules: {}, overrides: [{ files: '**/*.test.ts' }] }, false],
  [{ rules: { 'css/no-important': 'error', 'css/use-baseline': ['warn', { available: 2020, allowProperties: ['zoom'], allowPropertyValues: { display: ['ruby'] } }] }, language: 'css/css', languageOptions: { tolerant: true, customSyntax: { properties: { a: '<length>' } } } }, true],
  [{ rules: { 'css/use-baseline': ['warn', { allowPropertyValues: { display: ['nope'] } }] } }, false],
  [{ rules: {}, overrides: [{ files: ['**/*.css'], language: 'css/css', languageOptions: { tolerant: 'yes' } }] }, false],
  [{ rules: {}, overrides: [{ files: [] }] }, false],
  [{ rules: {}, overrides: [{ rules: { eqeqeq: ['warn', 'smarter'] } }] }, false],
  [{ rules: {}, overrides: [{ overrides: [] }] }, false],
  [{ rules: {}, ignores: 'dist/' }, false],
  [{ rules: {}, ignore: ['dist/'] }, false],
  [{ rules: {}, rule: {} }, false],
  [{ rules: {}, languageOptions: { sourceType: 'script', globals: { a: 'readonly', b: true }, parserOptions: { projectService: { allowDefaultProject: ['*.ts'] }, ecmaFeatures: { jsx: true } } } }, true],
  [{ rules: {}, languageOptions: { globals: { a: 'sometimes' } } }, false],
  [{ rules: {}, linterOptions: { reportUnusedDisableDirectives: 'error', reportUnusedInlineConfigs: 1, noInlineConfig: true } }, true],
  [{ rules: {}, linterOptions: { reportUnusedDisableDirective: 'error' } }, false],
]) {
  checked++;
  if (valid(config) !== wanted) fail(`${JSON.stringify(config)}: the schema ${wanted ? `does not take it: ${ajv.errorsText(valid.errors)}` : 'takes it'}`);
}
if (failures > 0) {
  console.error(`${failures} differences`);
  process.exit(1);
}
console.log(`${ported.length} rules, ${checked} cases${merged ? `, ${merged} of them only complete with the default options of the rule` : ''}`);
