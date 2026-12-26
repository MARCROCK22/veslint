// The ESLint side of tests/svelte-lint/postcss (pin.sh): the `rules` and the `settings` of the JSON
// configuration POSTCSS_CONFIG names, on .svelte files as a Svelte project lints them.
import fs from 'node:fs';
import { createRequire } from 'node:module';
import tseslint from '../../../build/eval/spider-byte/node_modules/typescript-eslint/dist/index.js';

const require = createRequire(import.meta.url);
const modules = '../../../build/upstream/svelte-deps/node_modules';
const config = JSON.parse(fs.readFileSync(process.env.POSTCSS_CONFIG, 'utf8'));
export default [
  {
    files: ['**/*.svelte'],
    languageOptions: {
      parser: require(`${modules}/svelte-eslint-parser`),
      parserOptions: { parser: tseslint.parser, projectService: true, tsconfigRootDir: import.meta.dirname, extraFileExtensions: ['.svelte'] },
    },
    plugins: { svelte: require(`${modules}/eslint-plugin-svelte`) },
    settings: config.settings ?? {},
    rules: config.rules,
  },
];
