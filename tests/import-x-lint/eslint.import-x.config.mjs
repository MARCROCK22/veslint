// The rules and the settings of config.json on the project of tests/import-x-lint, as a project with
// Vue and Svelte lints it: .vue files with vue-eslint-parser 10.4.2, .svelte files with
// svelte-eslint-parser 1.10.1 and the others with typescript-eslint's parser, which the other two read
// the scripts with. For pin.sh, which runs ESLint in the directory of the project.
import fs from 'node:fs';
import { createRequire } from 'node:module';
import path from 'node:path';
import { importX } from '../rules/import_x_plugin.mjs';

const require = createRequire(import.meta.url);
const typescriptParser = createRequire(path.resolve(import.meta.dirname, '../../build/eval/spider-byte/node_modules/x.js'))('@typescript-eslint/parser');
const parsers = {
  'vue-eslint-parser': require.resolve('../../build/upstream/vue-deps/node_modules/vue-eslint-parser'),
  'svelte-eslint-parser': require.resolve('../../build/upstream/svelte-deps/node_modules/svelte-eslint-parser'),
};
const { settings, rules } = JSON.parse(fs.readFileSync(process.env.IMPORT_X_CONFIG ?? path.join(import.meta.dirname, 'config.json'), 'utf8'));
// A parser of `import-x/parsers` is loaded from the packages of the project: here, by its path.
const named = settings['import-x/parsers'] ?? {};
settings['import-x/parsers'] = Object.fromEntries(Object.entries(named).map(([name, extensions]) => [parsers[name] ?? name, extensions]));

const parserOptions = { parser: typescriptParser, tsconfigRootDir: process.cwd(), extraFileExtensions: ['.vue', '.svelte'] };
export default [
  { settings, plugins: { 'import-x': importX }, languageOptions: { parserOptions } },
  { files: ['**/*.ts', '**/*.tsx'], languageOptions: { parser: typescriptParser }, rules },
  { files: ['**/*.vue'], languageOptions: { parser: require(parsers['vue-eslint-parser']) }, rules },
  { files: ['**/*.svelte'], languageOptions: { parser: require(parsers['svelte-eslint-parser']) }, rules },
];
