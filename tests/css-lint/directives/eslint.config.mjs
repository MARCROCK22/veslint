// Directive comments (ESLint's, in the language css/css), with the linterOptions of some files.
import css from '../../../build/upstream/css-deps/node_modules/@eslint/css/dist/index.js';

export default [
  { files: ['**/*.css'], plugins: { css }, language: 'css/css', rules: { 'css/no-empty-blocks': 'error', 'css/no-important': 'warn', 'css/relative-font-units': ['off', { allowUnits: ['em'] }], 'css/selector-complexity': ['off', { maxIds: 'none' }] } },
  { files: ['no-inline.css'], linterOptions: { noInlineConfig: true } },
  { files: ['unused-off.css'], linterOptions: { reportUnusedDisableDirectives: 'off' } },
  { files: ['unused-error.css'], linterOptions: { reportUnusedDisableDirectives: 'error' } },
  { files: ['unused-inline.css'], linterOptions: { reportUnusedInlineConfigs: 'error' } },
];
