// What rules.json is for ESLint: pin.sh gives ESLint this configuration and check.py gives veslint the
// JSON, where every plugin is there and the rules css/* are for the .css files, in css/css.
import fs from 'node:fs';
import css from '../../../build/upstream/css-deps/node_modules/@eslint/css/dist/index.js';
import * as parser from '../../../build/eval/spider-byte/node_modules/@typescript-eslint/parser/dist/index.js';

const json = JSON.parse(fs.readFileSync(new URL('./rules.json', import.meta.url), 'utf8'));
const isCss = rule => rule.startsWith('css/');
const rulesOf = (rules, wanted) => Object.fromEntries(Object.entries(rules).filter(([rule]) => isCss(rule) === wanted));

export default [
  { ignores: json.ignores },
  { files: ['**/*.ts'], plugins: { css }, languageOptions: { parser }, rules: rulesOf(json.rules, false) },
  { files: ['**/*.css'], plugins: { css }, language: 'css/css', rules: rulesOf(json.rules, true) },
  ...json.overrides,
];
