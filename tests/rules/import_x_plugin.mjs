// eslint-plugin-import-x 4.20.1, which the tests compare veslint with, from build/upstream/import-x
// (tests/upstream/README.md), with the resolvers its settings name: the ones it makes itself
// (createNodeResolver) and eslint-import-resolver-typescript 4.4.6.
//
// A resolver object of a configuration has its options in a closure. In a JSON configuration and in
// the cases of tests/rules/import-x it is what veslint makes of it when it reads an eslint.config
// (eslint_config.v): its interfaceVersion, its name and its options. reviveSettings makes the object
// again. A regular expression in a setting or an option (`ignore`) is `{"regexp": source, "flags":
// flags}`, which reviveOptions makes again.
import path from 'node:path';

const PACKAGES = path.resolve(import.meta.dirname, '../../build/upstream/import-x/node_modules');

export const importX = (await import(path.join(PACKAGES, 'eslint-plugin-import-x/lib/index.js'))).default;
const { createNodeResolver } = await import(path.join(PACKAGES, 'eslint-plugin-import-x/lib/node-resolver.js'));
const { createTypeScriptImportResolver } = await import(path.join(PACKAGES, 'eslint-import-resolver-typescript/lib/index.js'));

// no-unused-modules keeps in its module what every file it lints says of the others. resetUnusedModules
// makes it forget it, so that a case does not depend on the ones before it: with another `src`, the rule
// starts again.
export function resetUnusedModules() {
  const context = { options: [{ unusedExports: true, src: [import.meta.filename] }], settings: {}, languageOptions: {}, physicalFilename: import.meta.filename, filename: import.meta.filename };
  importX.rules['no-unused-modules'].create(context);
}

// The directory a case is linted from: the repository of the fixtures (DIR/repo of
// tests/upstream/import-x/setup.sh), or the fixtures for a file outside of it (DIR/tmp), or the root
// of the file system for one that is not there at all.
export const directoryOf = (fixtures, file) => (path.isAbsolute(file) ? path.parse(file).root : file.startsWith('repo/') ? path.join(fixtures, 'repo') : fixtures);

const RESOLVERS = {
  'eslint-plugin-import-x:node': createNodeResolver,
  'eslint-import-resolver-typescript': createTypeScriptImportResolver,
};

const revive = resolver => {
  const create = resolver?.interfaceVersion === 3 && 'options' in resolver && RESOLVERS[resolver.name];
  return create ? create(resolver.options ?? undefined) : resolver;
};

export function reviveSettings(given = {}) {
  const settings = reviveOptions(given);
  const next = settings['import-x/resolver-next'];
  if (!next) return settings;
  return { ...settings, 'import-x/resolver-next': Array.isArray(next) ? next.map(revive) : revive(next) };
}

export function reviveOptions(value) {
  if (Array.isArray(value)) return value.map(reviveOptions);
  if (typeof value !== 'object' || value === null) return value;
  if (typeof value.regexp === 'string') return new RegExp(value.regexp, value.flags);
  // JSON has no Infinity: no-cycle's `maxDepth` is null in the cases.
  return Object.fromEntries(Object.entries(value).map(([key, v]) => [key, key === 'maxDepth' && v === null ? Infinity : reviveOptions(v)]));
}
