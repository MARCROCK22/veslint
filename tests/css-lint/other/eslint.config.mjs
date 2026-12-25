// The .css files have rules of other plugins, and none of @eslint/css.
import css from '../../../build/upstream/css-deps/node_modules/@eslint/css/dist/index.js';
import stylistic from '../../../build/eval/spider-byte/node_modules/@stylistic/eslint-plugin/dist/index.js';
import unicorn from '../../../build/eval/spider-byte/node_modules/eslint-plugin-unicorn/dist/index.js';

export default [
  { files: ['**/*.css'], plugins: { css, unicorn, '@stylistic': stylistic }, language: 'css/css', rules: { 'unicorn/no-zero-fractions': 'error', '@stylistic/no-trailing-spaces': 'warn' } },
  { files: ['sub/*.css'], rules: { 'unicorn/no-zero-fractions': 'off', 'unicorn/escape-case': 'error' } },
  { files: ['*[-_]*.css'], rules: { 'unicorn/filename-case': 'error' } },
];
