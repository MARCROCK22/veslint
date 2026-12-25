// Files css-tree does not parse, with and without `tolerant`.
import css from '../../../build/upstream/css-deps/node_modules/@eslint/css/dist/index.js';

export default [
  { files: ['**/*.css'], plugins: { css }, language: 'css/css', rules: css.configs.recommended.rules },
  { files: ['tolerant/*.css'], languageOptions: { tolerant: true } },
];
