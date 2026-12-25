// ESLint configuration of tests/rule-throws: the rules of the JSON file the RULES variable names, the
// same ones veslint gets with --config. ESLint takes those options, and the rules throw with them: the
// .txt next to each JSON is what the eslint command prints then (cases.txt has the files of each).
import fs from 'node:fs';
import path from 'node:path';
import perfectionist from '../../build/upstream/perfectionist-deps/node_modules/eslint-plugin-perfectionist/dist/index.js';
import unicorn from '../../build/eval/spider-byte/node_modules/eslint-plugin-unicorn/dist/index.js';
import tseslint from '../../build/eval/spider-byte/node_modules/typescript-eslint/dist/index.js';
import { react } from '../rules/react_plugins.mjs';

const { rules, settings = {} } = JSON.parse(fs.readFileSync(path.join(import.meta.dirname, process.env.RULES), 'utf8'));

export default [
  {
    files: ['**/*.ts', '**/*.tsx'],
    languageOptions: {
      parser: tseslint.parser,
      parserOptions: { projectService: true, tsconfigRootDir: import.meta.dirname },
    },
    plugins: { '@typescript-eslint': tseslint.plugin, perfectionist, react, unicorn },
    settings,
    rules,
  },
];
