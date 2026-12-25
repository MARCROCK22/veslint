// The rules of other plugins that run on .css files too (rules/css_shared.v), with those of @eslint/css: the
// order of what they all say of a place, the comments that turn them on and off, and `*` rules veslint
// does not have.
import { createRequire } from 'node:module';
import css from '../../../build/upstream/css-deps/node_modules/@eslint/css/dist/index.js';
import stylistic from '../../../build/eval/spider-byte/node_modules/@stylistic/eslint-plugin/dist/index.js';
import unicorn from '../../../build/eval/spider-byte/node_modules/eslint-plugin-unicorn/dist/index.js';

const comments = createRequire(import.meta.url)('../../../build/upstream/plugins-new/node_modules/@eslint-community/eslint-plugin-eslint-comments');
const mine = { rules: { all: { meta: { languages: ['*'] }, create: () => ({}) } } };
const plugins = { '@eslint-community/eslint-comments': comments, '@stylistic': stylistic, css, mine, unicorn };
const isForCss = rule => ['*', 'css/css'].some(language => rule.meta.languages?.includes(language));
const all = (name, plugin, wanted = () => true) => Object.fromEntries(Object.keys(plugin.rules).filter(rule => wanted(plugin.rules[rule])).map(rule => [`${name}/${rule}`, 'error']));

export default [
  { files: ['**/*.css'], plugins, language: 'css/css', languageOptions: { tolerant: true } },
  // The rules in the order of the configuration, which decides among the reports of a place.
  {
    files: ['a.css', 'order.css', 'comments.css', 'crlf.css', 'unknown.css', 'unclosed.css', 'unclosed-url.css'],
    rules: { ...all('css', css), ...all('unicorn', unicorn, isForCss), '@stylistic/eol-last': 'warn', '@stylistic/linebreak-style': 'warn', '@stylistic/no-trailing-spaces': 'warn', 'mine/all': 'error', 'no-debugger': 'error', 'no-restricted-syntax': ['warn', 'Declaration', 'Atrule', 'String', 'Rule > Block', '*:exit'] },
  },
  {
    files: ['reversed.css'],
    rules: { 'no-restricted-syntax': ['warn', 'Declaration', 'Atrule', 'String', 'Url:exit'], '@stylistic/no-trailing-spaces': 'warn', ...Object.fromEntries(Object.entries({ ...all('css', css), ...all('unicorn', unicorn, isForCss) }).reverse()) },
  },
  {
    files: ['options.css'],
    rules: {
      'unicorn/string-content': ['error', { patterns: { no: 'yes' }, selectors: ['Declaration String', 'Url'] }],
      'unicorn/prefer-https': ['error', { ignore: ['http://ignored.com/', /example\.org/i] }],
      'unicorn/id-match': ['error', '^[a-z]+$'],
      'unicorn/relative-url-style': ['error', 'always'],
      'unicorn/comment-content': ['error', { ignore: [/^ keep/] }],
      'unicorn/prefer-named-character-references': ['error', { checkStrings: true }],
    },
    languageOptions: { templateEngineSyntax: { '{{': '}}' } },
  },
  {
    files: ['directives.css', 'inline.css'],
    rules: { 'css/no-important': 'error', 'unicorn/no-zero-fractions': 'error', 'unicorn/no-transition-all': 'warn', '@stylistic/no-trailing-spaces': 'error', 'unicorn/no-abusive-eslint-disable': 'error', ...all('@eslint-community/eslint-comments', { rules: Object.fromEntries(['disable-enable-pair', 'no-aggregating-enable', 'no-duplicate-disable', 'no-unlimited-disable', 'no-unused-enable', 'require-description'].map(rule => [rule, true])) }) },
  },
];
