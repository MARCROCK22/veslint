// Files in none of the projects typescript-eslint takes the types from (tests/run.sh): ESLint
// reports each as a fatal parsing error and lints the others. `service` gets the types from the
// project service: b.ts is in no tsconfig; nested/y.ts is in its parent's tsconfig, not in the
// closest one; solution/s.ts is in a project the closest tsconfig references; .generated/g.d.ts is
// in none. `project` gets them from the program of `parserOptions.project`. In `default-project`,
// allowDefaultProject matches d-in.ts, which the tsconfig has too, and d-out.ts and d-out2.ts,
// which only the default project has (with the options of default-project/tsconfig.json): it may
// have one file, so d-out2.ts is one too many; it does not match out.ts. typescript-eslint has one
// project service, with the options of the first file it lints with one, default-project/d-in.ts:
// moved/default-project/d-m.ts, matched from its own tsconfigRootDir, is one too many as well, and
// own/o-n.ts, matched by the patterns of its own configuration, is in no project. A jsconfig.json is
// a project too: j.ts, sub/k.ts, which the tsconfig.json closer to it does not have, and both/l.ts,
// which the tsconfig.json next to it does not. above/in/m.ts has a tsconfig.json above its
// tsconfigRootDir only. wide, stars and twice have options typescript-eslint rejects.
import tseslint from '../../build/eval/spider-byte/node_modules/typescript-eslint/dist/index.js';

const rules = { 'prefer-const': 'error', '@typescript-eslint/no-floating-promises': 'error' };
const plugins = { '@typescript-eslint': tseslint.plugin };
const service = (directory, projectService, others = { tsconfigRootDir: import.meta.dirname }) => ({
  files: [directory + '/**/*.ts'],
  languageOptions: { parser: tseslint.parser, parserOptions: { projectService, ...others } },
  plugins,
  rules,
});
export default [
  {
    files: ['service/**/*.ts'],
    languageOptions: { parser: tseslint.parser, parserOptions: { projectService: true, tsconfigRootDir: import.meta.dirname } },
    plugins,
    rules,
  },
  {
    files: ['project/**/*.ts'],
    languageOptions: { parser: tseslint.parser, parserOptions: { project: './project/tsconfig.json', tsconfigRootDir: import.meta.dirname } },
    plugins,
    rules,
  },
  {
    files: ['default-project/**/*.ts'],
    languageOptions: {
      parser: tseslint.parser,
      parserOptions: {
        projectService: {
          allowDefaultProject: ['default-project/d-*.ts'],
          defaultProject: 'default-project/tsconfig.json',
          maximumDefaultProjectFileMatchCount_THIS_WILL_SLOW_DOWN_LINTING: 1,
        },
        tsconfigRootDir: import.meta.dirname,
      },
    },
    plugins,
    rules,
  },
  service('jsconfig', true),
  service('above', true, { tsconfigRootDir: import.meta.dirname + '/above/in' }),
  service('moved', true, { tsconfigRootDir: import.meta.dirname + '/moved' }),
  service('own', { allowDefaultProject: ['own/o-*.ts'] }),
  service('wide', { allowDefaultProject: ['*'] }),
  service('stars', { allowDefaultProject: ['stars/a.ts', 'stars/**'] }),
  service('twice', true, { project: './twice/tsconfig.json', tsconfigRootDir: import.meta.dirname }),
];
