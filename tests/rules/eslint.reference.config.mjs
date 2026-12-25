// Reference config for tests/rules/reference.sh: typescript-eslint 8.77.0 (installed in build/eval
// by tests/eval_spider_byte.sh) and, for the `seyfert/*` rules, @slipher/eslint-plugin 1.1.0
// (build/upstream/seyfert, see tests/upstream/README.md). Each rule ported to veslint has a directory
// tests/rules/<rule id>/, and is enabled only on its cases.ts, cases.tsx, cases.vue and cases.svelte
// files: with its default options or, in a subdirectory with options.json, with those. A .vue file is
// read as a Vue project reads it: vue-eslint-parser 10.5.1 with typescript-eslint's parser and
// eslint-plugin-vue 10.14.0's processor (build/upstream/vue-deps); a .svelte file as a Svelte project
// reads it: svelte-eslint-parser 1.13.0 with typescript-eslint's parser and eslint-plugin-svelte
// 3.24.1's processor (build/upstream/svelte-deps). The rules of @eslint/css (`css/*`) have cases.css
// files, in the language css/css (build/upstream/css-deps).
import fs from 'node:fs';
import { createRequire } from 'node:module';
import path from 'node:path';
import tseslint from '../../build/eval/spider-byte/node_modules/typescript-eslint/dist/index.js';
import unicorn from '../../build/eval/spider-byte/node_modules/eslint-plugin-unicorn/dist/index.js';
import stylistic from '../../build/eval/spider-byte/node_modules/@stylistic/eslint-plugin/dist/index.js';
import perfectionist from '../../build/upstream/perfectionist-deps/node_modules/eslint-plugin-perfectionist/dist/index.js';
import marcrock from '../../build/eval/spider-byte/node_modules/@marcrock22/eslint/dist/rules/_.js';
import vueParser from '../../build/upstream/vue-deps/node_modules/vue-eslint-parser/dist/index.cjs';
// eslint-plugin-svelte's rules that read types load TypeScript 6.0.3 (see the module).
import './svelte/typescript6.mjs';
// eslint-plugin-import-x 4.20.4 (build/upstream/import-x).
import { importX } from './import_x_plugin.mjs';
// eslint-plugin-react, eslint-plugin-react-hooks and eslint-plugin-jsx-a11y (build/upstream/react-plugins).
import { reactPlugins } from './react_plugins.mjs';
import css from '../../build/upstream/css-deps/node_modules/@eslint/css/dist/index.js';

const { plugin: seyfert } = createRequire(import.meta.url)(
  '../../build/upstream/seyfert/node_modules/@slipher/eslint-plugin',
);
const vue = createRequire(import.meta.url)('../../build/upstream/vue-deps/node_modules/eslint-plugin-vue');
const svelteParser = createRequire(import.meta.url)('../../build/upstream/svelte-deps/node_modules/svelte-eslint-parser');
const svelte = createRequire(import.meta.url)('../../build/upstream/svelte-deps/node_modules/eslint-plugin-svelte');
// @eslint-community/eslint-plugin-eslint-comments 4.8.1 (build/upstream/plugins-new).
const eslintComments = createRequire(import.meta.url)('../../build/upstream/plugins-new/node_modules/@eslint-community/eslint-plugin-eslint-comments');
// eslint-plugin-promise 7.3.0 (build/upstream/plugins-new, tests/upstream/README.md).
const promise = createRequire(import.meta.url)('../../build/upstream/plugins-new/node_modules/eslint-plugin-promise');
// eslint-plugin-regexp 3.3.3 (build/upstream/plugins-new, tests/upstream/README.md).
const regexp = createRequire(import.meta.url)('../../build/upstream/plugins-new/node_modules/eslint-plugin-regexp');
const plugins = { css, '@typescript-eslint': tseslint.plugin, '@stylistic': stylistic, perfectionist, marcrock, promise, regexp, seyfert, unicorn, vue, svelte, '@eslint-community/eslint-comments': eslintComments, 'import-x': importX, ...reactPlugins };

// The directory of a rule is the one with an expected.txt, and its path is the rule's id
// (`@typescript-eslint/await-thenable`); the files of the packages in a node_modules do not count.
const ported = fs
  .readdirSync(import.meta.dirname, { recursive: true })
  .filter(file => path.basename(file) === 'expected.txt' && !file.split(path.sep).includes('node_modules'))
  .map(file => path.dirname(file))
  .sort();

// The rules of @eslint-community/eslint-plugin-eslint-comments and unicorn/no-abusive-eslint-disable report
// the directive comments themselves (an unused `eslint-enable`, a duplicate `eslint-disable`…): ESLint's own
// reports of unused directives are off on their fixtures, as in the RuleTester of the plugins' tests, and
// tests/run.sh and tools/lab/run.sh run veslint on them the same way.
const linterOptionsOf = rule =>
  rule.startsWith('@eslint-community/eslint-comments/') || rule === 'unicorn/no-abusive-eslint-disable'
    ? { linterOptions: { reportUnusedDisableDirectives: 'off' } }
    : {};

// The rules of @eslint/css, and the ones of other plugins with fixtures for CSS.
const withCss = ported
  .filter(rule => rule.startsWith('css/') || fs.readdirSync(path.join(import.meta.dirname, rule), { recursive: true }).some(file => path.basename(file) === 'cases.css'))
  .map(rule => ({ files: [`**/rules/${rule}/**/cases.css`], plugins, language: 'css/css', rules: { [rule]: 'error' }, ...linterOptionsOf(rule) }));

const withDefaults = ported.filter(rule => !rule.startsWith('css/')).flatMap(rule => [
  {
    files: [`**/rules/${rule}/**/cases.ts`, `**/rules/${rule}/**/cases.tsx`],
    languageOptions: {
      parser: tseslint.parser,
      parserOptions: { projectService: true, tsconfigRootDir: import.meta.dirname },
    },
    plugins,
    rules: { [rule]: 'error' },
    ...linterOptionsOf(rule),
  },
  {
    files: [`**/rules/${rule}/**/cases.vue`],
    languageOptions: {
      parser: vueParser,
      parserOptions: { parser: tseslint.parser, projectService: true, tsconfigRootDir: import.meta.dirname, extraFileExtensions: ['.vue'] },
    },
    plugins,
    ...linterOptionsOf(rule),
    processor: 'vue/vue',
    rules: { [rule]: 'error' },
  },
  {
    files: [`**/rules/${rule}/**/cases.svelte`],
    languageOptions: {
      parser: svelteParser,
      parserOptions: { parser: tseslint.parser, projectService: true, tsconfigRootDir: import.meta.dirname, extraFileExtensions: ['.svelte'] },
    },
    plugins,
    ...linterOptionsOf(rule),
    processor: 'svelte/svelte',
    rules: { [rule]: 'error' },
  },
]);

// A subdirectory with options.json (the list of options of the rule) tests other options, where
// `{"regexp", "flags"}` is a regular expression (as eslint_config.v writes them).
const revived = (key, value) => (typeof value?.regexp === 'string' ? new RegExp(value.regexp, value.flags) : value);
const withOptions = ported.flatMap(rule =>
  fs
    .readdirSync(path.join(import.meta.dirname, rule), { recursive: true })
    .filter(file => path.basename(file) === 'options.json')
    .map(file => ({
      files: [`**/rules/${rule}/${path.dirname(file)}/cases.ts`, `**/rules/${rule}/${path.dirname(file)}/cases.tsx`, `**/rules/${rule}/${path.dirname(file)}/cases.vue`, `**/rules/${rule}/${path.dirname(file)}/cases.svelte`, `**/rules/${rule}/${path.dirname(file)}/cases.css`],
      rules: {
        [rule]: [
          'error',
          ...JSON.parse(fs.readFileSync(path.join(import.meta.dirname, rule, file), 'utf8'), revived),
        ],
      },
    })),
);

export default [...withDefaults, ...withCss, ...withOptions];
