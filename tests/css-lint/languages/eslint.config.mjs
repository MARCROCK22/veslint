// The languages of a configuration: @eslint/css with a name of its own, languages veslint does not have,
// a .css file that is JavaScript for ESLint, ignored files, and the rules of another plugin.
import css from '../../../build/upstream/css-deps/node_modules/@eslint/css/dist/index.js';
import { data } from '../data.mjs';

const mine = { rules: { all: { meta: { languages: ['*'] }, create: () => ({}) } } };

export default [
  { ignores: ['ignored/**', '**/*.min.css'] },
  { files: ['**/*.css'], ignores: ['script/**'], plugins: { styles: css, mine }, language: 'styles/css', rules: { 'styles/no-important': 'warn', 'mine/all': 'error', 'styles/no-empty-blocks': 'error' } },
  { files: ['**/theme/*.css'], rules: { 'styles/no-important': 'off', 'styles/relative-font-units': ['error', { allowUnits: ['em'] }] } },
  { files: ['script/*.css'], rules: {} },
  { files: ['**/*.json'], plugins: { json: data }, language: 'json/data' },
  { files: ['**/*.md'], plugins: { markdown: data }, language: 'markdown/data' },
];
