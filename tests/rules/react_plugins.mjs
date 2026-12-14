// The React plugins the tests compare veslint with, from build/upstream/react-plugins
// (tests/upstream/README.md): eslint-plugin-react 7.37.5, eslint-plugin-react-hooks 7.1.1 and
// eslint-plugin-jsx-a11y 6.10.2.
//
// eslint-plugin-react 7.37.5 does not support ESLint 10: some of its rules call methods ESLint 10
// removed (`context.getFilename`, `sourceCode.isSpaceBetweenTokens`…) and throw. It runs through
// `fixupPluginRules` of @eslint/compat, as in a project with ESLint 10. The other two support what
// ESLint 10 has and run as they are.
import { createRequire } from 'node:module';

const require = createRequire(new URL('../../build/upstream/react-plugins/package.json', import.meta.url));
const { fixupPluginRules } = require('@eslint/compat');

export const react = fixupPluginRules(require('eslint-plugin-react'));
export const reactHooks = require('eslint-plugin-react-hooks');
export const jsxA11y = require('eslint-plugin-jsx-a11y');
// By the namespace of their rules.
export const reactPlugins = { react, 'react-hooks': reactHooks, 'jsx-a11y': jsxA11y };
