// The files of `eslint --fix` (fixed/).
import css from '../../../build/upstream/css-deps/node_modules/@eslint/css/dist/index.js';

export default [{ files: ['**/*.{css,pcss}'], plugins: { css }, language: 'css/css', rules: { 'css/no-duplicate-imports': 'error', 'css/no-invalid-at-rules': 'error', 'css/no-important': 'error', 'css/no-empty-blocks': 'warn' } }];
