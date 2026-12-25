// The example of issue #70.
import css from '../../../build/upstream/css-deps/node_modules/@eslint/css/dist/index.js';
import * as parser from '../../../build/eval/spider-byte/node_modules/@typescript-eslint/parser/dist/index.js';

export default [
  { files: ['**/*.ts'], languageOptions: { parser }, rules: { 'no-debugger': 'error' } },
  { files: ['**/*.css'], plugins: { css }, language: 'css/css', rules: css.configs.recommended.rules },
];
