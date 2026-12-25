// The files of `eslint --fix` with the rules of other plugins (fixed/).
import css from '../../../build/upstream/css-deps/node_modules/@eslint/css/dist/index.js';
import stylistic from '../../../build/eval/spider-byte/node_modules/@stylistic/eslint-plugin/dist/index.js';
import unicorn from '../../../build/eval/spider-byte/node_modules/eslint-plugin-unicorn/dist/index.js';

const isForCss = rule => ['*', 'css/css'].some(language => rule.meta.languages?.includes(language));
const all = (name, plugin) => Object.fromEntries(Object.keys(plugin.rules).filter(rule => name === 'css' || isForCss(plugin.rules[rule])).map(rule => [`${name}/${rule}`, 'error']));

export default [
  { files: ['**/*.css'], plugins: { css, '@stylistic': stylistic, unicorn }, language: 'css/css', languageOptions: { tolerant: true }, rules: { ...all('css', css), ...all('unicorn', unicorn), '@stylistic/eol-last': 'warn', '@stylistic/no-trailing-spaces': 'warn', 'unicorn/string-content': ['error', { patterns: { no: 'yes' } }] } },
  { files: ['line-breaks.css'], rules: { '@stylistic/linebreak-style': 'error' } },
];
