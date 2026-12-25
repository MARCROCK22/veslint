// This configuration has nothing to say about CSS; styles/eslint.config.mjs has.
import * as parser from '../../../build/eval/spider-byte/node_modules/@typescript-eslint/parser/dist/index.js';

export default [{ files: ['**/*.ts'], languageOptions: { parser }, rules: { 'no-debugger': 'error' } }];
