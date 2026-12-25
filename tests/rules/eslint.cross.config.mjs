// All the ported rules, with their default options, on every fixture of tests/rules: for
// tests/rules/cross.sh, which compares what ESLint and veslint report for a rule on the fixtures of
// the other rules. The `seyfert/*` rules are those of @slipher/eslint-plugin 1.1.0
// (build/upstream/seyfert).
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
// @eslint/css 2.0.1 (build/upstream/css-deps).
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
const plugins = { '@typescript-eslint': tseslint.plugin, '@stylistic': stylistic, perfectionist, marcrock, promise, regexp, seyfert, unicorn, vue, svelte, '@eslint-community/eslint-comments': eslintComments, 'import-x': importX, ...reactPlugins };

const root = import.meta.dirname;
// The directory of a rule is the one with an expected.txt, and its path is the rule's id; the files
// of the packages in a node_modules do not count.
// The options of the rules whose schema needs some (tests/rules/required_options.json).
const required = JSON.parse(fs.readFileSync(path.join(root, 'required_options.json'), 'utf8'));
const all = fs
  .readdirSync(root, { recursive: true })
  .filter(file => path.basename(file) === 'expected.txt' && !file.split(path.sep).includes('node_modules'))
  .map(file => path.dirname(file))
  // CROSS_RULES (cross.sh): only some of them.
  .filter(rule => new RegExp(process.env.CROSS_RULES ?? '').test(rule))
  .sort();
// The rules that run on .css files are the ones with a fixture of CSS; those without any other are for
// that language alone.
const fixtures = new Map(all.map(rule => [rule, fs.readdirSync(path.join(root, rule), { recursive: true }).map(file => path.basename(file)).filter(file => /^cases\.\w+$/.test(file))]));
const forCss = all.filter(rule => fixtures.get(rule).includes('cases.css'));
const ported = all.filter(rule => fixtures.get(rule).some(file => file !== 'cases.css'));
const withOptions = rules => Object.fromEntries(rules.map(rule => [rule, required[rule] ? ['error', ...required[rule]] : 'error']));
export default [
  { files: ['**/cases.css'], plugins: { ...plugins, css }, language: 'css/css', rules: withOptions(forCss) },
  {
    files: ['**/cases.ts', '**/cases.tsx'],
    languageOptions: {
      parser: tseslint.parser,
      parserOptions: { projectService: true, tsconfigRootDir: root },
    },
    plugins,
    rules: withOptions(ported),
  },
  // The .vue fixtures (of the vue/* rules), as a Vue project reads them: vue-eslint-parser 10.5.1 with
  // typescript-eslint's parser and eslint-plugin-vue 10.14.0's processor.
  {
    files: ['**/cases.vue'],
    languageOptions: {
      parser: vueParser,
      parserOptions: { parser: tseslint.parser, projectService: true, tsconfigRootDir: root, extraFileExtensions: ['.vue'] },
    },
    plugins,
    processor: 'vue/vue',
    rules: withOptions(ported),
  },
  // The .svelte fixtures (of the svelte/* rules), as a Svelte project reads them: svelte-eslint-parser
  // 1.13.0 with typescript-eslint's parser and eslint-plugin-svelte 3.24.1's processor.
  {
    files: ['**/cases.svelte'],
    languageOptions: {
      parser: svelteParser,
      parserOptions: { parser: tseslint.parser, projectService: true, tsconfigRootDir: root, extraFileExtensions: ['.svelte'] },
    },
    plugins,
    processor: 'svelte/svelte',
    rules: withOptions(ported),
  },
];
