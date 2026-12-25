// The files that are CSS for ESLint are the ones whose configuration says so, whatever their extension.
import css from '../../../build/upstream/css-deps/node_modules/@eslint/css/dist/index.js';
import * as parser from '../../../build/eval/spider-byte/node_modules/@typescript-eslint/parser/dist/index.js';
import { data } from '../data.mjs';

const rules = { 'css/no-important': 'error', 'css/no-empty-blocks': 'error', 'css/no-invalid-properties': 'error', 'css/no-invalid-at-rules': 'error' };

export default [
  { ignores: ['skip/', '**/*.min.pcss'] },
  { plugins: { css } },
  { files: ['**/*.ts'], ignores: ['sheet.ts'], languageOptions: { parser }, rules: { 'no-debugger': 'error' } },
  { files: ['**/*.{css,pcss,postcss}', 'sheet.ts'], language: 'css/css', rules },
  { files: ['**/*.scss'], language: 'css/css', languageOptions: { tolerant: true }, rules },
  // A pattern with no extension, one that is a function, and two that a file must match.
  { files: ['plain/styles*'], language: 'css/css', rules },
  { files: [file => file.endsWith('.wxss')], language: 'css/css', rules },
  { files: [['**/*.sss', '!sub/**']], language: 'css/css', rules },
  // What the elements after it say of a file that has the language already.
  { files: ['sub/**/*'], rules: { 'css/no-important': 'warn' } },
  { files: ['**/*.less'], plugins: { data }, language: 'data/data' },
];
