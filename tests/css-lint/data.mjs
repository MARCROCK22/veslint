// A plugin with a language of a few lines, `data`, which stands for the ones of @eslint/json,
// @eslint/markdown and the rest: it takes any text and has no rules.
import { TextSourceCodeBase } from '../../build/upstream/css-deps/node_modules/@eslint/plugin-kit/dist/esm/index.js';

class DataSource extends TextSourceCodeBase {
  * traverse() {}
}

export const data = {
  languages: {
    data: {
      fileType: 'text',
      lineStart: 1,
      columnStart: 1,
      nodeTypeKey: 'type',
      validateLanguageOptions() {},
      parse: ({ body }) => ({ ok: true, ast: { type: 'Data', range: [0, body.length] } }),
      createSourceCode: ({ body }, { ast }) => new DataSource({ text: body, ast }),
    },
  },
};
