// The ESLint side of tests/vue-lint/globals (pin.sh): the rules and the parserOptions of the JSON
// configuration GLOBALS_CONFIG names, on the .vue, .svelte and .ts files of the project ESLint runs in,
// each with its parser and all with typescript-eslint's.
import fs from 'node:fs';
import { createRequire } from 'node:module';
import vueParser from '../../../build/upstream/vue-deps/node_modules/vue-eslint-parser/dist/index.cjs';
import tseslint from '../../../build/eval/spider-byte/node_modules/typescript-eslint/dist/index.js';

const svelteParser = createRequire(import.meta.url)('../../../build/upstream/svelte-deps/node_modules/svelte-eslint-parser');
const config = JSON.parse(fs.readFileSync(process.env.GLOBALS_CONFIG, 'utf8'));
const parserOptions = { parser: tseslint.parser, tsconfigRootDir: process.cwd(), ...config.languageOptions.parserOptions };
export default [
  { files: ['**/*.vue'], languageOptions: { parser: vueParser, parserOptions } },
  { files: ['**/*.svelte'], languageOptions: { parser: svelteParser, parserOptions } },
  { files: ['**/*.ts'], languageOptions: { parser: tseslint.parser, parserOptions } },
  { files: ['**/*.vue', '**/*.svelte', '**/*.ts'], plugins: { '@typescript-eslint': tseslint.plugin }, rules: config.rules },
];
