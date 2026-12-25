// Only a .css file is under this configuration.
import css from '../../../../build/upstream/css-deps/node_modules/@eslint/css/dist/index.js';

export default [{ files: ['**/*.css'], plugins: { css }, language: 'css/css', rules: { 'css/no-empty-blocks': 'error' } }];
