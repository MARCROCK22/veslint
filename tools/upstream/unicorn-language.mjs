// Stands in for the plugins of ESLint's other languages (@eslint/css, @eslint/json, @eslint/markdown,
// @html-eslint/eslint-plugin, eslint-plugin-toml, eslint-plugin-yml, eslint-soml) while
// tools/gen_upstream_cases.mjs loads the test files of eslint-plugin-unicorn: their cases are not
// TypeScript and are skipped. Also for the plugin's own index.js, which only their node:test tests use.
const language = new Proxy(() => {}, { get: () => language });
export default language;
