// A directory with a configuration of its own, where nothing but it says that its files are CSS.
import css from '../../../../build/upstream/css-deps/node_modules/@eslint/css/dist/index.js';

export default [{ files: ['**/*.styl'], plugins: { styles: css }, language: 'styles/css', rules: { 'styles/no-important': 'error' } }];
