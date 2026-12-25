// languageOptions.customSyntax: data, a function that gives it, and what veslint does not take, the
// parsers of tailwind-csstree, which are functions.
import css from '../../../build/upstream/css-deps/node_modules/@eslint/css/dist/index.js';
import { tailwind4 } from '../../../build/upstream/css-deps/node_modules/tailwind-csstree/dist/index.js';

const rules = { 'css/no-invalid-properties': 'error', 'css/no-invalid-at-rules': 'error', 'css/no-empty-blocks': 'error' };

export default [
  { files: ['**/*.css'], plugins: { css }, language: 'css/css', rules },
  {
    files: ['data.css'],
    languageOptions: {
      customSyntax: {
        properties: { 'my-size': '<my-length> | auto', color: '| <my-color>', gone: null },
        types: { 'my-length': '<length> | <my-unit>', 'my-unit': '1x | 2x', 'my-color': 'brand | accent' },
        atrules: { 'my-rule': { prelude: '<custom-ident>', descriptors: { size: '<length>' } }, bare: null, media: { prelude: '| <custom-ident>' }, 'font-face': { descriptors: { shade: 'light | dark' } } },
        units: { length: ['px', 'zz'] },
        cssWideKeywords: ['mine'],
      },
    },
  },
  { files: ['function.css'], languageOptions: { customSyntax: defaults => ({ ...defaults, properties: { ...defaults.properties, 'my-size': '<length>' } }) } },
  { files: ['tailwind.css', 'more/tailwind.css'], languageOptions: { customSyntax: tailwind4 } },
];
