# Changelog

Each version is a release on GitHub with the veslint binaries (Linux arm64 and x64, with glibc and with musl; macOS arm64 and x64; Windows x64) and the VS Code extension. The section of a version is the text of its release.

## 0.55.0

**Most of the known differences with ESLint are gone.** There is one new rule, 1,540 in all: the ones veslint had give now what ESLint gives in cases that the "Limits" of the README, or the lists of the comparisons, left out (#77). A project can get problems it did not get from veslint before: the ones ESLint reports.

- **Vue:**
  - `vue/no-restricted-syntax`, `no-restricted-syntax` and the `ignores` of `vue/html-indent` take selectors of any node of a template (`VElement`, `VAttribute`, `VText`…).
  - Pug templates are linted when `parserOptions.templateTokenizer` names `vue-eslint-parser-template-tokenizer-pug`. With any other tokenizer the template is not linted, and a warning says so.
  - The scripts of `.vue` and `.svelte` files without `import` or `export` see the global names of the other components as in ESLint.
  - The rules that compare lines give ESLint's result in `.vue` files with a U+2028, a U+2029 or a CR without its LF.
  - `vue/space-in-parens` checks the parentheses of a `v-bind()` in a `<style>` too.
  - `vue/no-bare-strings-in-template` no longer overflows the stack on a tag that starts with a digit.
- **Svelte:**
  - `svelte/valid-compile` gives every error of JavaScript that Svelte's compiler has and TypeScript does not (a `break` outside a loop, a duplicated parameter, `super` outside a method, a reserved word as a name…), at its exact place.
  - The errors of the expressions of the markup are the ones of Svelte's own parser.
  - The places of `svelte/valid-compile` in a script go through the transpiled JavaScript and its source map, as in eslint-plugin-svelte.
  - A `<style lang="postcss">` is compiled when the project's PostCSS configuration has no plugins.
  - A component without a script is typed as JavaScript, as in ESLint.
  - `no-useless-return` reports a `return` at the top of a component's script, `unicorn/consistent-boolean-name` and other rules of unicorn no longer read a type parameter of the `generics` attribute as a type alias, and the report of a component's file name (`unicorn/name-replacements`) ends where the file does.
- **Types:**
  - The messages that print a type have the text of TypeScript 6, the one typescript-eslint uses: where a long type is cut, the quotes, the escapes and the optional members. The members of a union may still come in another order.
  - `prefer-readonly-parameter-types` reads the branches of a conditional type as they are declared, and `no-unnecessary-type-assertion` knows whether a property of any mapped type is readonly.
  - The specifiers with `from: "package"` name each file as TypeScript does, also the ones that a `/// <reference path>` brings.
  - The properties missing on the `this` of an object of options, and the ones assigned to a function, have the type ESLint gives them.
- **Parsing errors** are the ones of typescript-eslint's parser in dozens more cases of broken code.
- **The configuration:**
  - An option whose pattern is not a regular expression, or whose selector does not parse, stops the run as in ESLint: the same text, exit code 2 and no file fixed.
  - The options a comment gives to a rule veslint does not have are validated, with ESLint's error. A directive for such a rule is reported as unused when nothing in the file could use it.
  - The comments that configure rules read `undefined`, dates between `#` and a quoted `"__proto__"` as ESLint does.
  - The cache of resolved configurations sees the new files of the directories a configuration lists, the modules it looked for and were not there, and the new `tsconfig.json` files of a glob. It does not keep a configuration that runs a command or asks for the date or a random number. `VESLINT_CONFIG_CACHE=0` is no longer needed for those.
  - The patterns of `allowDefaultProject` are the ones of the first configuration with the project service, and a `jsconfig.json` is a project.
- **CSS:**
  - A file that the configuration gives `language: "css/css"` is linted as CSS whatever its name (`.pcss`, `.postcss`, `.scss` with `tolerant`…), given by name or found in a directory, also with `--fix`, `--rule`, a JSON configuration and `--server`. The extension for VS Code does it for `.css`, `.pcss`, `.postcss`, `.scss` and `.less`.
  - Stylesheets with the `customSyntax` of tailwind-csstree (`tailwind3`, `tailwind4`) are linted, with the parsers of its version 0.4.4.
  - New rule: `@eslint-community/eslint-comments/no-unused-disable`. As with ESLint 10, it reports nothing.
  - `unicorn/no-shorthand-property-overrides` takes `!ie`, or any other `!word`, for an important declaration, as the rule does.
  - About 20 % less time on 300 published stylesheets.
- **Languages and Unicode:**
  - `eslint-plugin-perfectionist` (`locales`) and `react/jsx-sort-props` (`locale`): the names are sorted in the order of any locale, with its fallbacks and Unicode extensions (`['xx', 'de-u-co-phonebk']`, `kn`, `kf`), as `localeCompare` does in Node 24. An invalid locale stops the run with ESLint's error. The constants that rules evaluate have `localeCompare` with locales too.
  - The rules that read URLs (`unicorn/prefer-https`, `unicorn/relative-url-style`, `unicorn/no-url-in-search-params`…) read domains outside ASCII and `xn--` domains as Node does (UTS #46).
  - Letter case, identifiers and halves of a surrogate pair follow JavaScript in every rule: the names of the groups of `unicorn/prefer-string-replace-all` and the `alphabet` of perfectionist, among others.
  - `unicorn/consistent-compound-words` takes a fifth of the time on small CSS files, and two thirds on TypeScript.
- **Constants and regular expressions:**
  - The rules that evaluate constants (`prefer-find`, `only-throw-error`, `prefer-includes`…) evaluate also `Date`, `Date.parse` and `Date.UTC`, in the time zone of the machine; symbol keys, the prototype objects and the properties of builtin functions; and the builtin functions that others call (`[x].some(JSON.stringify)`).
  - BigInts and strings can be as large as V8's, and expressions thousands of levels deep. Constants that use other constants many times no longer take minutes.
  - A regular expression has no limit of two million steps, and backreferences work in groups with modifiers.
- **`import-x`:** 16 more resolvers: alias, alias-array, custom-alias, jest, vite, meteor, reactnative, react-native, nuxt, jsconfig, module-alias, babel-plugin-root-import, exports, exports-imports, @tophat's require and oxc.
- **Fixed:**
  - `no-useless-constructor`: the report of a constructor with type parameters ends after them.
  - `no-unused-vars`: the default value of a rest parameter (an error) no longer counts as an assignment or a use.
  - `--server` no longer fails on a later request after it has read a temporary program.
  - `bun` gets the script that resolves an `eslint.config.*` through its standard input, not as an argument.

## 0.54.0

**62 rules more, 1,539 in all.** A rule that a configuration already had and veslint skipped with a warning is now linted, so a project that uses it can get problems it did not get from veslint before: the ones ESLint reports.

- **ESLint core:** the 60 rules that were missing (#74), so the 199 of ESLint 10.17.0 that are not deprecated: `no-undef`, `no-unused-vars`, `no-console`, `no-shadow`, `complexity`, `camelcase`, `sort-keys`, `sort-imports`, `one-var`, `func-style`, `no-magic-numbers`, `no-param-reassign`, `require-await`… A `.vue` or `.svelte` file is linted with them too.
- **More rules on `.css` files** (#74): besides the 15 of @eslint/css, veslint runs there the 29 rules of eslint-plugin-unicorn that are for CSS too (two are new: `unicorn/indent` and `unicorn/no-loss-of-precision`, for CSS alone), `@stylistic/eol-last`, `@stylistic/linebreak-style`, `@stylistic/no-trailing-spaces`, the 8 of @eslint-community/eslint-plugin-eslint-comments, `no-restricted-syntax` and `import-x/no-extraneous-dependencies`. A stylesheet that a configuration lints can get problems from the rules it already had.
- **Fixed** (#74):
  - A problem of a comment that configures ESLint (`Definition for rule … was not found`) comes before the reports of the rules at the same place, as ESLint prints them.
  - In a module, `await` as the name of a type, of a type parameter or of the parameter of an arrow function (`type await = 1`, `await => 1`) was a parsing error, and ESLint takes it.
  - `.vue` files with two scripts: a `//` comment that ends one of them ends without the spaces after it, as for ESLint; and `vue/script-indent` and `vue/html-indent` see a line that starts with a U+2028 or a U+2029.
  - `.vue` files with two scripts: `vars-on-top` no longer reports a `var` that is on top of the second one.
  - `.svelte` files: `@typescript-eslint/no-shadow` no longer reports a name because of a `{#snippet}` declared after it; the parameters of a `{#snippet}` are not those of a function for `default-param-last`, `max-params`, `no-inferrable-types`, `no-explicit-any`, `no-duplicate-type-constituents` and `no-unused-destructure-type-properties` of typescript-eslint; `@typescript-eslint/naming-convention` takes the names of the `generics` attribute for type parameters only; `no-sequences` reports `{a, b}`; `@stylistic/space-before-function-paren`, `@stylistic/function-paren-newline` and `@typescript-eslint/prefer-readonly-parameter-types` see the functions inside the parameters of a `{#snippet}` and the heads of the other blocks; `no-useless-assignment` does not take `export { a } from 'b'` for a use of `a`; and `svelte/no-inner-declarations` reports a function after a label.
  - `prefer-const`, `no-useless-assignment` and `no-unused-vars` skip the variables another rule of the configuration marks as used, as in ESLint.
  - `@typescript-eslint/no-shadow` and `no-unused-vars` read `import type A = require('a')` as an import of a type, `no-promise-executor-return` sees `new (Promise)(…)`, `@typescript-eslint/require-await` and the other rules that report the head of a function take the one of an `accessor` field as ESLint does, and `prefer-readonly`, `no-unused-private-class-members` and `no-unused-vars` see `constructor(private undefined: any)`.

## 0.53.0

**346 rules more, 1,477 in all, and CSS files.** A rule that a configuration already had and veslint skipped with a warning is now linted, so a project that uses these plugins can get problems it did not get from veslint before: the ones ESLint reports.

- **eslint-plugin-unicorn:** the 277 rules that were missing (#73), so all 382 of version 81. 160 of them use types.
- **@stylistic/eslint-plugin:** the 39 that were missing (#73), so all 94: the 20 of JSX, `padding-line-between-statements`, `max-len`, `lines-around-comment`, `multiline-comment-style`, `operator-linebreak`…
- **eslint-plugin-perfectionist:** the 10 that were missing (#73), so all 24: `sort-objects`, `sort-interfaces`, `sort-object-types`, `sort-modules`, `sort-jsx-props`…
- **CSS** (#70, #71): veslint lints `.css` files with the 15 rules of @eslint/css 2.0.1, with the problems, positions, fixes, suggestions and parsing errors ESLint gives, also in VS Code. A project whose configuration has no CSS is linted as before. For each other language of a configuration (JSON, Markdown, HTML) veslint prints a notice: it does not lint those files.
- **New versions** (#73): the rules are those of ESLint 10.17.0, typescript-eslint 8.77.0 (with `no-unsafe-class-instance-assignment`, `no-unsafe-operand` and `no-unused-destructure-type-properties`, which are new), eslint-plugin-unicorn 81.0.2, @stylistic/eslint-plugin 6.1.1, eslint-plugin-perfectionist 5.14.0, eslint-plugin-vue 10.14.0 (with `no-deprecated-html-elements` and `no-dollar-el`), eslint-plugin-import-x 4.20.4 and eslint-plugin-svelte with Svelte 5.63.0. The types are those of TypeScript 7.1.2 instead of 7.1.0-beta.
- **Faster with types, with more memory** (#73): all the rules on the TypeScript compiler take 20 % less time and 32 % more memory (6.4 → 8.4 GB); on zod 2 % less time and 8 % more memory, on recharts 5 % and 11 %. A lint without types stays as it was.
- **Fixed** (#73):
  - An index signature such as `[...other]: T` left its file without linting, and nothing said so.
  - Nodes that had no type, so the rules that need it reported nothing there: a method with a comment after its decorator, a class that extends something in parentheses, the names of a nested namespace, a field with a comment before its `;`, the exports of a `<script setup>` next to a `<script>`.
  - The attributes of an import (`with { type: 'json' }`) are no longer read as an object literal by `no-dupe-keys`, `object-shorthand`, `@typescript-eslint/no-deprecated` and others, and a class with a decorator between `export` and `default` is read as ESLint reads it.
  - `no-const-assign` and `no-shadow-restricted-names` see the variable of a `for…in` or `for…of`.
  - `.vue` files: the fixes in a template with CRLF line ends or with entities (`&lt;`), the columns after a lone CR, U+2028 or U+2029, and the names of a `<script setup>`, which the `<script>` next to it does not see.
  - `.svelte` files: the rules that look at the statement next to another one, or at the function around it, take the scripts and the blocks of the template (`{#if}`, `{#each}`, `{@const}`) as ESLint does.
  - `veslint . src` failed with "all of the files … are ignored", and a file given by its name and by its folder was linted twice (#71).

## 0.52.1

- **Half of a surrogate pair** (#66), such as the escape `\ud83d` of a cut emoji, in a JSON configuration (the `alphabet` of a `perfectionist/*` rule) or in the text of an open file: veslint said that the configuration was `not valid JSON` and ended with code 2, and `veslint --server` (the editor) refused the text. Both are linted now.
- Internal (#66): built with a newer V. The output is the same as that of 0.52.0 on zod, recharts, the TypeScript compiler and the tests of the rules, and so are the time and the memory.

## 0.52.0

**283 rules more, 1,131 in all.** A rule that a configuration already had and veslint skipped with a warning is now linted, so a project that uses these plugins can get problems it did not get from veslint before: the ones ESLint reports.

- **React:** the 103 rules of eslint-plugin-react (#55, #58) and the 29 of eslint-plugin-react-hooks (#55, #64): `rules-of-hooks`, `exhaustive-deps` and the ones that report what the React Compiler finds, whose analysis is ported to V.
- **eslint-plugin-jsx-a11y:** its 39 rules (#55, #60).
- **eslint-plugin-import-x:** its 52 rules (#59, #62), with the resolvers of the plugin, of `eslint-import-resolver-node` and of `eslint-import-resolver-typescript`. `no-cycle` on recharts takes 2.8 s, 21.1 s with ESLint. A resolver written in JavaScript is not run: veslint prints a warning that names it. Yarn Plug'n'Play is not supported.
- **eslint-plugin-regexp:** the 60 rules that were missing, so all 82 (#54).
- **`overrides` in a JSON configuration** (#52): other rules, options and settings for the files of some patterns (`{"files": ["**/*.test.ts"], "rules": {…}}`), merged in order as ESLint merges the objects of an `eslint.config.*`, without `bun` nor ESLint.
- **Linux arm64, and Alpine** (#51): veslint for Linux arm64 with glibc, and static binaries for Linux with musl (x64 and arm64), on the release, on npm and in the VS Code extension's `veslint: Update veslint`.
- **Syntax errors as ESLint gives them** (#53): a file ESLint's parser rejects gets ESLint's text and position.
- **The same fix as ESLint when two rules disagree** (#57): of two fixes of one range, such as those of `@stylistic/indent` and `vue/script-indent`, veslint could apply the one ESLint does not; it now sorts the problems of a position as ESLint does.
- **Faster without types** (#56): 5 to 9 % fewer instructions.
- **Fixed:**
  - `veslint --server` (the editor) could crash on any platform when it linted one file after another (#51).
  - On macOS, veslint kept in memory nearly everything it had linted (#51): all the rules on all the test files went from 7 GB to 1.6 GB, and from 22 minutes to 3.
  - On Windows (#51), a file created while the editor was open failed in the rules that need types, a file outside every project could stop the run with an error, and `veslint: Update veslint` failed when Git's `tar` was first in the `PATH`.
  - `@typescript-eslint/consistent-type-exports` no longer reports `export * from './x.json'` (#61), and `@stylistic/indent` is the same as ESLint's on the `generics` attribute of a `.svelte` file (#53).

## 0.51.0

- **`ignores` in a JSON configuration** (#49): a `veslint.config.json` can leave files out, with the patterns of an ESLint configuration (`"ignores": ["src/generated", "**/*.test.ts"]`), relative to the folder of the JSON. Until now a JSON had no way to do it, and veslint linted those files without a word.
- **A warning for what veslint does not read in a JSON configuration** (#49): a section such as `ignore` or `files` was dropped in silence; the warning now names it.
- **A JSON schema** (#49) for the JSON configuration, in the npm package: with `"$schema": "./node_modules/@marcrock22/veslint/schema.json"` an editor completes and checks the rules and their options.
- **Only ignored files** (#49): when ESLint's configuration ignores every file given, veslint prints ESLint's `File ignored…` warning for each one and ends with code 0, as ESLint does, instead of failing with "does not enable any veslint rule". In VS Code such a file has no problems, and the status bar says why.
- **VS Code:** a problem of a whole file, such as `… was not found by the project service`, is shown at the start of the file.

## 0.50.0

- **macOS** (#44, by socram03): veslint for macOS on Apple silicon (`darwin-arm64`) and Intel (`darwin-x64`), as `veslint-<version>-darwin-<arch>.tar.gz` on the release, the npm packages `@marcrock22/veslint-darwin-arm64` and `-darwin-x64` (installed by `@marcrock22/veslint`), and the VS Code extension's `veslint: Update veslint`. A file given through a symlinked directory where its tsconfig is not, or the other way round (on macOS `/var` is `/private/var`), is linted with its types.
- **A top-level `await` of a script with `projectService` or `project`** (#47): typescript-eslint lints the program's AST of a file even when no rule needs types, and in a file without `import` or `export` (a script for the program) `await (x)` calls a function `await` and `await []` is a parsing error. veslint parsed such a file as a module since 0.47.0, and reported problems where ESLint gives a `Parsing error`; it now reads it as ESLint does.

## 0.49.0

- **Less memory with TypeScript's parser** (#43): the memory 0.47.0 added is gone. Peak memory, 0.48.0 → 0.49.0:
  - the TypeScript compiler's sources: 584 → 352 MiB without types, 989 → 657 MiB with no-floating-promises, 1,926 → 1,708 MiB with the 23 type-aware rules;
  - zod: 157 → 143 MiB without types, 260 → 212 MiB with no-floating-promises.

  In a lint with types, each file's AST in TypeScript's program is converted instead of parsing the file a second time. no-floating-promises on the TypeScript compiler: 2.3 s → 1.7 s.
- **TypeScript's parser for everything else** (#45): the scripts and templates of `.vue` files, `.svelte` files and `.svelte.ts` modules, and `veslint --server` (the editor) now parse with TypeScript's parser, as plain TypeScript files do since 0.47.0. The editor's first lint of a file is faster: the TypeScript compiler's `parser.ts` 209 → 153 ms. A re-lint after an edit without types costs a few milliseconds more: TypeScript's parser parses the whole text, where tree-sitter reparsed only what changed. In the editor, code that tree-sitter's grammar read wrongly now gets ESLint's problems and parsing errors: an unterminated `/*` in a `.svelte` script, legacy octal literals.
- **JSDoc types** `T!`, `?T` and `*` in a type no longer give a spurious `@typescript-eslint/no-explicit-any`.

## 0.48.0

- **`@stylistic/indent`** (#39), with all its options and fixes, on .ts, .tsx, .vue and .svelte files: the lines that the fixes of `curly`, `@stylistic/nonblock-statement-body-position` and `@stylistic/multiline-ternary` add are indented in the next fix pass, as with ESLint. @marcrock22/eslintcf 0.0.3 enables it.
- **A file outside every TypeScript project no longer stops the run** (#37). veslint finds a file's project as typescript-eslint does (the closest tsconfig whose program has it, its references, the tsconfigs above); a file no project has gets ESLint's `Parsing error: … was not found by the project service …` and the other files are linted and fixed. Files of `allowDefaultProject` are linted with a program of their own, and projects made only of `references` (`files: []`) work.
- **`--fix` on Windows retries a file another process holds** (#36), for up to a minute, instead of stopping with "cannot write …"; a file it still cannot write is reported with its problems and the run goes on with the others (exit code 1).
- **`marcrock/numeric-separators` leaves prefixed literals alone** (#38): `0o755`, `0O777777`, `0B101010`, `0X123456` and their BigInts are no longer fixed into code that does not parse, nor an uppercase exponent.

## 0.47.0

- **TypeScript's own parser.** veslint parses TypeScript files with TypeScript 7's parser instead of tree-sitter's grammar, through a converter that gives the same tree, so every rule reports the same problems. With the 56 rules of @eslint/js and typescript-eslint recommended: the TypeScript compiler's sources 2.59 s → 1.76 s, zod 0.37 s → 0.29 s, recharts 0.39 s → 0.32 s; with no-floating-promises: 2.84 s → 2.21 s, 0.54 s → 0.46 s, 0.60 s → 0.52 s; with the 23 type-aware rules: the TypeScript compiler 9.40 s → 8.52 s, recharts 3.50 s → 3.39 s. It uses more memory for now (the TypeScript compiler without types 375 → 574 MiB). `VESLINT_PARSER=tree-sitter` parses with tree-sitter's grammar as before; `.vue` and `.svelte` scripts and `veslint --server` still do.
- Closer to ESLint: code TypeScript rejects (such as the octal literal `010`) gives ESLint's parsing error instead of being linted; `await (1)` in a module is an `await` expression; no-proto, no-iterator and no-caller no longer report inside `typeof a.b` and `import()` types, and no-unnecessary-qualifier reports the qualifiers of `import()` types, as ESLint does. `x as T ** 2` is read as TypeScript 6 and ESLint read it.

## 0.46.0

- **Faster, with less memory.** veslint reads every syntax tree through compact rows of its own and frees tree-sitter's tree as soon as they are built. With the 56 rules of @eslint/js and typescript-eslint recommended: the TypeScript compiler's sources 3.08 s → 2.59 s (495 → 375 MiB), zod 0.43 s → 0.37 s, recharts 0.42 s → 0.39 s; with the 23 type-aware rules: the TypeScript compiler 10.17 s → 9.40 s (1,940 → 1,801 MiB), zod 1.90 s → 1.83 s. In the editor, re-linting a file after an edit: without types the TypeScript compiler 145 → 101 ms and zod 50 → 38 ms, with types the TypeScript compiler 601 → 563 ms and zod 248 → 229 ms.
- The first step towards parsing with TypeScript's own parser: a converter from TypeScript's syntax tree to the same rows, identical to tree-sitter's on zod, recharts, the TypeScript compiler and the test corpus but where tree-sitter is wrong, and 3.4–4.3 times faster. Lints do not use it yet.

## 0.45.0

- **Faster on large projects.** A lint of the command line takes every CPU by default, a worker per thread as tsgolint has, instead of a CPU of each core: the type checker of a worker on the other thread of a core repeats little of the others' work. The TypeScript compiler's sources: 11.51 s → 10.17 s with the 23 type-aware rules (1,812 → 1,940 MiB), 3.35 s → 2.88 s with no-floating-promises, 3.68 s → 3.08 s with the 56 rules of @eslint/js and typescript-eslint recommended; recharts 3.71 s → 3.55 s, 0.66 s → 0.61 s and 0.48 s → 0.42 s. zod with no-floating-promises is a little slower, 0.50 s → 0.55 s (each checker resolves zod's types again), and still faster than oxlint. `VESLINT_CPUS` keeps choosing; `--server` and `VESLINT_TSGO=process` keep two CPUs.
- A lint with more than one worker no longer searches each file's text once per rule name before the workers start (0.15 s of the TypeScript compiler's sources). `VESLINT_TIMELINE=<file>` writes which worker linted each file and when.

## 0.44.0

- **Faster with types.** veslint no longer receives the whole syntax tree of every file from TypeScript: TypeScript finds the nodes veslint names, and sends a file's tree only when a rule walks it. With no-floating-promises alone: the TypeScript compiler's sources 3.79 s → 3.35 s (857 → 705 MiB), zod 0.52 s → 0.50 s; with the 23 type-aware rules: the TypeScript compiler 11.95 s → 11.51 s, zod 1.92 s → 1.88 s. `VESLINT_TSGO_WHOLE_AST=1` keeps the old way.
- The first lint of a file in the editor with the type-aware rules: the TypeScript compiler 1.37 s → 1.29 s, zod 462 → 434 ms.

## 0.43.0

- **A faster re-lint in the editor after an edit.** `veslint --server` parses the new text of a file from the tree of its last one (tree-sitter's incremental parse, kept only where it gives the tree of a parse from scratch), keeps the configuration it resolved and loaded while nothing it came from changed, and answers a request that changes nothing with its last answer. After an edit, with the 56 rules of @eslint/js and typescript-eslint recommended: zod 89 → 54 ms, recharts 45 → 25 ms, the TypeScript compiler 221 → 150 ms; with the 23 type-aware rules: zod 317 → 255 ms, recharts 274 → 252 ms, the TypeScript compiler 761 → 614 ms. `VESLINT_INCREMENTAL=0` turns the incremental parse off.
- **Faster with types, with less memory.** Each type crosses from TypeScript to veslint once per worker, rules ask for the types of nodes by index, and on the command line the collector keeps the memory it freed instead of giving it back to the system. With the 23 type-aware rules: the TypeScript compiler's sources 13.5 s → 12.0 s (1,963 → 1,741 MiB), zod 2.09 s → 1.92 s, recharts 3.90 s → 3.75 s.
- A faster start: the collector's heap grows before veslint's constants are made.

## 0.42.0

- **Faster without types, with the same results.** no-fallthrough builds the ESTree and the code paths only of the functions that contain a `switch`; no-unused-vars, no-unsafe-optional-chaining, no-require-imports, no-array-constructor, prefer-spread and no-dupe-else-if skip work that cannot report; tree-sitter is compiled for link-time optimization. With the 56 rules of @eslint/js and typescript-eslint recommended: the TypeScript compiler's sources 5.1 s → 3.8 s (663 → 399 MiB), zod 0.52 s → 0.47 s, recharts 0.54 s → 0.49 s.
- **A faster first lint in the editor.** `veslint --server` takes the configuration of a file out of a resolution it already saved for more files (a run on the project, or an earlier request), instead of starting bun for every new file, and builds no TypeScript program while no rule needs types. The first lint of a file: zod 0.92 s → 0.12 s without types and 1.24 s → 0.49 s with the 23 type-aware rules, the TypeScript compiler 1.53 s → 0.26 s and 2.23 s → 1.47 s.
- `--bench` splits the parse: tree-sitter alone, the flat tree, freeing it, reading the files.

## 0.41.0

- **Faster type-aware linting, with the same results.** The hot type walks of unbound-method, no-unnecessary-type-assertion and no-base-to-string, and the lookups of a property or a built-in symbol (await-thenable, no-floating-promises, no-misused-promises and others), run in TypeScript's Go code in one request each instead of many small requests from V (`VESLINT_TSGO_HELPERS=0` keeps the V walks, for comparison); the answers are read straight from Go's buffer; what the rules of a file asked about each node is kept in one table instead of five maps; tree-sitter's answers to the fields asked of each node are kept; and veslint allocates less per file and per answer. With the 23 type-aware rules of recommendedTypeChecked: the TypeScript compiler's sources 16.1 s → 13.7 s (2,421 → 1,954 MiB), recharts 4.4 s → 3.9 s, zod 2.4 s → 2.1 s; no-floating-promises alone is now faster than oxlint on zod and recharts.

## 0.40.0

- **Faster type-aware linting, with the same results.** Type requests no longer pay for the growth of V's maps; no-unsafe-enum-comparison keeps the types of enums per checker instead of rebuilding unions like `SyntaxKind` at every comparison; unbound-method, no-unsafe-assignment and no-unsafe-argument stop asking types they do not read; no-implied-eval builds the scopes of a file only when a call needs them; TypeScript's Go code puts off its first garbage collection until the program is built; each worker lints a run of consecutive files, so the checkers resolve fewer of the same types; and veslint's own collector marks in parallel. With the 23 type-aware rules of recommendedTypeChecked: the TypeScript compiler's sources 22 s → 16 s, recharts 5.3 s → 4.4 s (faster than oxlint now), zod 2.8 s → 2.4 s; in the editor, a file of the TypeScript compiler is re-linted in 0.89 s after an edit (1.17 s before).

## 0.39.0

- **Much faster, with the same results.** TypeScript 7.1.0-beta is now linked into veslint itself (a Go library built from the commit of the npm package), so asking for types is a function call instead of a message to another process; the files are linted by parallel workers (one per CPU core) that share one TypeScript program, each with its own checker; and the work done for every file is cheaper (the parents of the nodes and a flat copy of the tree from one walk, getDeclaredVariables indexed, no-explicit-any on tree-sitter, fewer allocations). On the TypeScript compiler's sources with the 23 type-aware rules of recommendedTypeChecked: 50 s → 22 s; on zod: 6.6 s → 2.8 s; in the editor, a file of zod is re-linted in 0.36 s after an edit (0.62 s before). `VESLINT_TSGO=process` keeps the separate tsgo process.
- **Speed in the README:** charts and tables of veslint, ESLint, oxlint and Biome on zod, recharts and the TypeScript compiler, on the command line and in the editor, with how many of ESLint's problems each tool reports (`tests/bench/run.sh`, `docs/bench/`).
- **eslint-plugin-regexp 3.3.3: 22 rules** (control-character-escape, grapheme-string-literal, hexadecimal-escape, letter-case, no-control-character, no-empty-alternative, no-empty-group, no-empty-string-literal, no-escape-backspace, no-extra-lookaround-assertions, no-invalid-regexp, no-invisible-character, no-lazy-ends, no-legacy-features, no-missing-g-flag, no-non-standard-flag, no-obscure-range, no-octal, no-standalone-backslash, no-trivially-nested-quantifier, no-useless-character-class, no-useless-dollar-replacements), with every case of their own tests. The regular expression parser follows @eslint-community/regexpp 4.12.3 (Unicode 17).
- Building veslint from source needs Go 1.27 (README, "Building from source").

## 0.38.1

- **A directive comment that names a rule of typescript-eslint** (`// eslint-disable-next-line @typescript-eslint/no-explicit-any`) in a project whose `eslint.config.*` does not load typescript-eslint's plugin is ESLint's error "Definition for rule '…' was not found", not an unused directive. `--print-config` now says whether the configuration loads that plugin (`typescriptEslint`); a resolved configuration saved by an older veslint keeps working as before.
- Found comparing the 25 rules of 0.38.0 with ESLint on zod, recharts, the TypeScript compiler, ky and a Discord bot (identical) and on 5,972 `.vue` and 1,892 `.svelte` files: the Vue and Svelte comparisons of the tests load the two new plugins.

## 0.38.0

- **@eslint-community/eslint-plugin-eslint-comments 4.8.1: all 8 rules** (`disable-enable-pair`, `no-aggregating-enable`, `no-duplicate-disable`, `no-restricted-disable`, `no-unlimited-disable`, `no-unused-enable`, `no-use`, `require-description`; `no-unused-disable` is deprecated and not ported), with every case of their own tests. `no-restricted-disable` matches rule names with a port of the `ignore` package 7.0.14.
- **eslint-plugin-promise 7.3.0: all 17 rules**, with their options and the fixes of `no-new-statics` and `prefer-catch`, and every case of their own tests (522).
- **typescript-eslint rules:** a generator or an accessor named `constructor` (`*constructor() {}`, `get constructor() {}`) is a method, not the class's constructor, in the nine rules that look for the constructor (`promise-function-async`, `naming-convention`, `no-misused-promises`, `strict-void-return`, `prefer-readonly`…); `no-unnecessary-type-assertion` no longer reports the `!` that ends an optional chain on the left of an assignment (`c?.d! = b`); `naming-convention` writes U+2028 and U+2029 of a `custom.regex` as `\u2028` and `\u2029` in its message, as ESLint does.

## 0.37.0

- **Parsing errors as ESLint gives them.** A TypeScript file its parser rejects is ESLint's fatal `Parsing error` (TypeScript's first syntactic diagnostic, at its place), not a warning with partial results; syntax only veslint's grammar does not read is still linted on with a warning. The same for the scripts of `.vue` files, at the place vue-eslint-parser gives, also with a `<script>` and a `<script setup>` together. In `.svelte` files, an error of the Svelte compiler in a template expression comes before one of the script, as in ESLint.
- **JSX in `.vue` and `.svelte` files** is read only with `parserOptions.ecmaFeatures.jsx`, as typescript-estree reads it, whatever the `lang`: `lang="tsx"` alone is TypeScript (`<T>x` a type assertion, `<div/>` a parsing error), as in ESLint. With `ecmaFeatures.jsx`, the template's expressions and the parses without a program take JSX, and the script's parse with a program (`project`, `projectService`) does not. `.svelte` files with `lang="tsx"` are linted (they were skipped as JavaScript).
- **Grammar:** `T!` in a type (a JSDoc non-null type, which TypeScript parses and reports) is read, and estree/ gives typescript-estree's `TSJSDocNonNullableType`, `TSJSDocNullableType` (`?T`) and `TSJSDocAllType` (`*`) (`?T` and `*` were `any`). `export as namespace a` alone is a script, as in typescript-estree.
- **An `eslint.config.*` that loads eslint-plugin-vue** (or any plugin that prints while it loads: @stylistic/eslint-plugin-js's deprecation notice) no longer fails with "the resolved configuration is not valid JSON".
- `make` rebuilds veslint when only the Vue, Svelte, Svelte compiler or PostCSS ports changed.

## 0.36.0

- **Grammar: code written one token per line reads as TypeScript reads it.** A line break no longer splits what TypeScript reads on: a member name with its `(` or `<` on the next line (`a⏎() {}`), `static`, `get` and `set` before a name on the next line, `export { … }⏎from 'm'`, `let⏎x = 1`; and a line break after `yield` ends it, as in TypeScript. Also read now: an accessibility modifier after `abstract` or `readonly`, `@(d).e` decorators, and `[k in o]: T` after another member of a type literal (a computed property, not a mapped type). On 197,411 files only 57 trees change, all toward what typescript-estree gives; the rules see the right nodes in such code (the fixtures of the indent rules of eslint-plugin-vue and eslint-plugin-svelte are written that way), and 2,321 known differences with ESLint are gone.
- **`@typescript-eslint/prefer-readonly`** reports an abstract property over the whole node, as ESLint does.

## 0.35.3

- **Svelte: a `runes` function in `parserOptions.svelteConfig`** of an `eslint.config.*` (`runes: ({ filename }) => …`) is called for each `.svelte` file with its path when ESLint resolves the configuration, as svelte-eslint-parser and eslint-plugin-svelte call it; the parse, the types and the rules (`svelte/valid-compile`…) follow what it gives (it was taken as unset), also from a saved `--print-config`, which keeps it per file.

## 0.35.2

- **`parserOptions` of an `eslint.config.*` kept whole:** `vueFeatures`, `svelteFeatures` and `svelteConfig` given in an `eslint.config.*` were lost (only a JSON configuration passed them on); now they reach the parse and the rules.
- **Vue:** `parserOptions.vueFeatures` is read (`filter`, `interpolationAsNonHTML`, `styleCSSVariableInjection`, `customMacros`), as vue-eslint-parser reads it; `export type { … }` in a `<script setup>` next to a `<script>` is the fatal parsing error ESLint gives; `lang="TS"`, `lang="typescript"` and other spellings of TypeScript are linted as TypeScript, as with typescript-eslint's parser.
- **Svelte:** `lang="TS"` and other spellings are TypeScript too; `bind:value={x}` no longer makes `no-const-assign` (and `no-class-assign`, `no-func-assign`, `no-global-assign`) report `x`, as in ESLint; a `runes` written as a function in `svelte.config.js` is unset, as svelte-eslint-parser reads it (in `parserOptions.svelteConfig` it is a limit: veslint does not call JavaScript functions; README).
- Internal: 21 helpers of eslint-plugin-vue ported twice by parallel batches are one each now (the output is the same).

## 0.35.1

- **Svelte: the runes setting of the configuration in the parse**, as svelte-eslint-parser resolves it (`parserOptions.svelteFeatures.runes`, then `<svelte:options runes>`, then `compilerOptions.runes` of `parserOptions.svelteConfig` or `svelte.config.js`): with `runes: false` the runes are not declared and `$bindable` props are plain, in the types and the scopes the rules see (it was only read by the svelte/* rules).
- **`vue/max-len` in `.svelte` files** measures the whole file, as ESLint does with svelte-eslint-parser's tokens (a long HTML comment after `</script>` was not measured).
- Test tooling: `tests/vue-lint` and `tests/svelte-lint` compare again (the Vue configuration no longer loads the svelte/* rules; the Svelte one gives svelte-eslint-parser TypeScript 6, as its JavaScript files need), pinned with every rule.

## 0.35.0

- **eslint-plugin-svelte complete: all 86 rules.** `svelte/valid-compile` and the `unused` message of `svelte/no-unused-svelte-ignore` give the Svelte compiler's warnings (accessibility, unused CSS selectors, runes, `$:`…) from a port of the analysis of Svelte 5.56.0's `compile()` to V (`svelte_compiler/`), with no JavaScript runtime: identical to `compile()` on 6,319 files. `svelte/indent` and `svelte/@typescript-eslint/no-unnecessary-condition` complete the plugin. `<style>` blocks in sass, less or stylus are left out of the compiler's input (their CSS warnings are missing).
- **`svelte.config.js` is read** without running it, as svelte-eslint-parser reads it: `compilerOptions.runes` and `kit.files` (`parserOptions.svelteConfig` takes precedence).
- **eslint-plugin-vue complete: all 256 rules**, with `vue/html-indent` and `vue/script-indent` (eslint-plugin-vue's indent engine).
- **Warnings are told from errors, as in ESLint:** a problem of a rule set to `"warn"` ends its line with the field `warning`, in the output, with `--fixes` and in the answers of `--server` (README, "The line format"); the line of an error is the same as before.
- **VS Code extension:** each problem is shown with its rule's level, an error as an error and a warning as a warning, as the ESLint extension does. `veslint.severity` is now `auto` by default; `error`, `warning`, `information` or `hint` still show every problem of a rule with that severity. With an older veslint, `auto` shows them all as errors.

## 0.34.0

- **eslint-plugin-svelte 3.24.1: 83 of its 88 rules**, on the template, the `<style>` and the script of `.svelte` files (and on the `.svelte.ts` modules and TypeScript files the script rules also lint):
  - **Template:** `button-has-type`, `no-at-html-tags`, `no-target-blank`, `valid-each-key`, `require-each-key`, `html-quotes`, `html-self-closing`, `mustache-spacing`, `shorthand-attribute`, `shorthand-directive`, `sort-attributes`, `max-attributes-per-line`, `no-useless-mustaches`… and `svelte/comment-directive` with the plugin's processor (`<!-- eslint-disable -->` in templates).
  - **Styles:** `no-dupe-style-properties`, `prefer-style-directive`, `no-unused-class-name`, `consistent-selector-style`, `valid-style-parse`…, on a port of postcss, postcss-safe-parser, postcss-scss and postcss-selector-parser (`postcss/`).
  - **Script:** stores (`require-store-reactive-access`, `no-store-async`…), runes (`prefer-svelte-reactivity`, `prefer-writable-derived`, `no-unnecessary-state-wrap`…), `$:` reactivity (`infinite-reactive-loop`, `no-reactive-reassign`…), SvelteKit (`no-navigation-without-resolve`, `valid-prop-names-in-kit-pages`…), `no-unused-props`, and the plugin's versions of `prefer-const`, `no-inner-declarations` and `no-trailing-spaces`.
- Each one gives what ESLint gives and passes the cases of its upstream tests (with `lang="ts"` for the JavaScript ones). Left: `svelte/indent`, `svelte/valid-compile` and the `unused` message of `svelte/no-unused-svelte-ignore`, which needs the Svelte compiler's warnings (being ported). `svelte.config.js` is not read: its `kit.files.routes` and `compilerOptions.runes` can be given as `parserOptions.svelteConfig` and `parserOptions.svelteFeatures.runes`.

## 0.33.0

- **Svelte files (`.svelte`), their TypeScript script:** `veslint .` brings the `.svelte` files and the `.svelte.ts` modules, and every rule veslint has (with types) lints their `<script lang="ts">` as ESLint does with svelte-eslint-parser 1.10.1 and typescript-eslint's parser: runes, stores (`$store`), `$:` statements, props, snippets and generics as svelte-eslint-parser models them, with the same problems, positions, fixes and suggestions (compared on 1,890 Svelte files with every rule, `tests/svelte-lint`). Types come from the code typescript-eslint type-checks for a `.svelte`, given to the TypeScript 7 compiler as a file of its own that is never written to disk; in other files, `import App from './App.svelte'` keeps the type of the `*.svelte` declaration, as in ESLint. `--fix`, `--server` and the VS Code extension handle `.svelte` too. The parser (`svelte/`) is a port of svelte-eslint-parser and of the Svelte 5 compiler's template parser it reads.
- **Not yet:** the rules of eslint-plugin-svelte (they come in the next versions). A `.svelte` whose script is JavaScript is not linted (veslint reads TypeScript only), with a warning.

## 0.32.0

- **93 more rules of eslint-plugin-vue 10.12.1: 254 of its 256** (`vue/html-indent` and `vue/script-indent` come later):
  - **Template:** 23 rules, among them `attributes-order`, `max-len`, `max-attributes-per-line`, `html-self-closing`, `singleline-` and `multiline-html-element-content-newline`, `padding-line-between-blocks` and `-tags`, `valid-v-for`, `valid-v-model`, `valid-v-slot`, `no-duplicate-class-names`, `no-unsupported-features` and `block-lang`.
  - **Template and component:** 22 rules, among them `no-undef-components`, `no-unused-components`, `no-undef-properties`, `no-unused-properties`, `no-mutating-props`, `require-explicit-emits`, `no-unused-emit-declarations`, `v-on-handler-style` and `component-name-in-template-casing`.
  - **Components:** 48 rules on the script side, among them `order-in-components`, `define-macros-order`, `require-default-prop`, `require-valid-default-prop`, `no-setup-props-reactivity-loss`, `no-ref-as-operand`, `no-async-in-computed-properties`, `no-dupe-keys`, `sort-keys`, `block-order` and the `html-comment-*` rules. Props declared by type (`defineProps<T>()`) get their runtime types and `required` from the TypeScript checker, and `withDefaults` its defaults.
- Each one gives what ESLint gives and passes the cases of its upstream tests: 10,085 cases of eslint-plugin-vue in all, 5 of them known differences.
- **Fixes found with all the rules together:** a `.vue` with both `<script>` and `<script setup>` no longer reports the variables of the setup's inner functions as unused (vue-eslint-parser leaves those scopes out of the tree); `vue/no-undef-properties` reports a name where ESLint does whatever the order of the rules; `vue/no-parsing-error` gives TypeScript's message for an unterminated string.

## 0.31.0

- **112 more rules of eslint-plugin-vue 10.12.1 (161 of its 256):**
  - **Template:** 28 rules, among them `attribute-hyphenation`, `v-on-event-hyphenation`, `html-quotes`, `html-closing-bracket-newline` and `-spacing`, `first-attribute-linebreak`, `this-in-template`, `no-unused-vars`, `no-dupe-v-else-if`, `v-slot-style`, `no-deprecated-slot-attribute` and `valid-v-memo`.
  - **Components:** 46 rules on the script side, with the detection of Vue components (options objects, `defineComponent`, `<script setup>` and its macros: `defineProps`, `defineEmits`, `defineModel`…), among them `prop-name-casing`, `require-prop-types`, `require-default-export`, `no-reserved-keys`, `no-props-shadow`, `define-props-declaration` and `component-definition-name-casing`. Eight of them read types, as their TypeScript versions do.
  - **The template's expressions:** the 38 rules that apply an ESLint or @stylistic rule to them (`vue/eqeqeq`, `vue/no-extra-parens`, `vue/space-infix-ops`, `vue/object-curly-spacing`…), each with ESLint's or @stylistic's version as eslint-plugin-vue picks it (@stylistic when the project has it).
- Each one gives what ESLint gives and passes the cases of its upstream tests: 2,795 cases of eslint-plugin-vue in all, 2 of them known differences (`tests/upstream/known.txt`).

## 0.30.0

- **eslint-plugin-vue 10.12.1, the first 49 rules: the templates of `.vue` files are linted.** `vue/comment-directive` (`<!-- eslint-disable -->`, `-line`, `-next-line` and `eslint-enable` in a template, with the unused ones reported as the `vue/vue` processor does), `vue/no-parsing-error` (TypeScript's own messages for template expressions), the `valid-v-*` rules (bind, cloak, html, once, pre, text, show, if, else-if, else, is, on), the `no-deprecated-*` template rules, `require-v-for-key`, `no-use-v-if-with-v-for`, `v-on-style`, `v-bind-style`, `html-end-tags`, `mustache-interpolation-spacing` and more: the README lists them. Each one gives what ESLint gives, with its fixes, and passes the cases of its upstream tests (the ones with a JavaScript script are run with `lang="ts"`, their expectation taken from ESLint on the converted case). The other `vue/*` rules come in the next versions and are skipped with a warning.

## 0.29.0

- **Vue files (`.vue`), their TypeScript script:** `veslint .` brings the `.vue` files, and every rule veslint has (with types) lints their `<script lang="ts">` and `<script setup lang="ts">` as ESLint does with vue-eslint-parser 10.4.2 and typescript-eslint's parser: the same problems, positions, fixes and suggestions (compared on 5,963 Vue files with every rule, `tests/vue-lint`). Types come from the code typescript-eslint type-checks for a `.vue`, given to the TypeScript 7 compiler as a file of its own that is never written to disk; in other files, `import App from './App.vue'` keeps the type of the `*.vue` declaration, as in ESLint. `--fix`, `--server` and the VS Code extension handle `.vue` too.
- **Not yet:** the rules of eslint-plugin-vue and the template (they come in the next versions). A `.vue` whose script is JavaScript is not linted (veslint reads TypeScript only), with a warning.
- **A file given by name that is neither TypeScript nor Vue** (`.js`, `.md`…) is rejected with a clear message, instead of failing in the compiler.

## 0.28.0

- **The resolved configuration is cached:** resolving an `eslint.config.*` starts bun and loads ESLint and every plugin, more than a second for a usual configuration. veslint now saves what ESLint resolved in `node_modules/.cache/veslint` and uses it again until something it came from changes: the configuration, a file or module it reads (the plugins too), an environment variable it reads, the files to lint, or the `eslint.config.*` that applies to a folder. On @marcrock22/eslintcf, `veslint .` goes from 3.8 s to 2.1 s, and `--print-config` from 1.7 s to 0.06 s. `VESLINT_CONFIG_CACHE=0` turns it off.
- **A resolved configuration saved outside the project** (`--print-config`) finds none of its files, since its paths are relative to its own folder: the README says where to save it, and the error names the folder its paths are relative to.

## 0.27.0

- **On npm:** `npm install --save-dev @marcrock22/veslint` (or `bun add -d`, `pnpm add -D`) installs the `veslint` command: `npx veslint .`. The package runs the binary of your platform, which npm installs with the optional dependency `@marcrock22/veslint-linux-x64` or `@marcrock22/veslint-win32-x64`, together with the TypeScript 7 compiler it uses. Each release publishes them (`npm/`, `npm/stage.sh`).
- **The extension uses the project's veslint from npm:** with `veslint.path` not set, the binary of `@marcrock22/veslint` in the workspace's `node_modules` (npm, pnpm, bun or yarn) comes before the one `veslint: Update veslint` downloaded, so the editor lints with the version the project pins; such a workspace is not updated from GitHub.
- **The compiler is looked for as Node resolves a dependency:** in the `node_modules` next to the binary, as before, and otherwise in the closest `node_modules` above it, where npm may install it.

## 0.26.1

- **`--fix` no longer grows in memory with every pass:** V keeps a closure, and what it captures, alive until it is released, and closures of the rules captured the checker of the pass, with its caches. `--fix` makes a checker per pass, so none was freed: on `src/services` of the TypeScript compiler (168 files) veslint went over 5 GB and took more than 20 minutes. Each file is now linted in a closure lifetime that releases them: on 73 of those files, 108 s and 470 MB, where it took 158 s and 5.3 GB (ESLint: 102 s, 2.8 GB). `veslint --server`, which lints again on every change, gained the same.
- **Fixes:** `no-loop-func` and `strict` end the report of a method at the end of the method (it ended after its parameters); `@stylistic/list-style` writes a private name without its `#` in its messages (`'signal'`), as the value of its token is in typescript-estree.
- **`--bench`:** `slowest_rules` lists every rule that ran, slowest first (it listed 20).
- **`tests/eval_eslintcf.sh`** has four more projects: seyfert, valibot and ky (downloaded at a pinned commit) and, when named, `src/services` of the TypeScript compiler. veslint reports what ESLint does in all of them, but for the members of unions TypeScript 7.1 orders otherwise, and `--fix` leaves the same files but where veslint fixes otherwise on purpose (`sort-switch-case`, `(infer M)[]`).

## 0.26.0

- **@stylistic/eslint-plugin 6.0.1:** the 54 `@stylistic/*` rules follow 6.0.1 (they followed 5.10.0) and pass the cases of its tests. What changes for a configuration:
  - `@stylistic/exp-list-style` is now `@stylistic/list-style`; its overrides take `multiLine` (not `multiline`), and the new option `empty` handles empty lists, imports and exports.
  - New defaults: `dot-location` is `property`, and `no-multi-spaces` has no `exceptions`.
  - Options removed: `"avoid-escape"` and a boolean `allowTemplateLiterals` of `quotes`, `"unix"` and `"windows"` of `eol-last`, the boolean of `no-mixed-spaces-and-tabs`, `overrides.arrow` of `type-annotation-spacing` (which no longer checks `=>`). A configuration that still has them is rejected, as ESLint does.
  - New options: `before` and `after` of `type-generic-spacing`, `ignoreOperators` of `space-infix-ops`, the `questionMark` override and `"ignore"` of `type-annotation-spacing`.
  - What the rules report: the `=` of a type parameter's default is checked by `space-infix-ops` (no longer by `type-generic-spacing`); the space before a class body's `{` by `space-before-blocks` (no longer by `keyword-spacing`); `keyword-spacing` checks `for await` as `for` and keeps comments in its fixes; `no-extra-parens` checks more type positions and JSX spread attributes and keeps the parentheses of an arrow body that starts with an object literal; `list-style` finds the `]` of a typed array pattern and the `)` of a call whose last argument is parenthesized (it no longer undoes `type-annotation-spacing` on `([a, b]: T) => …`); and fixes in `block-spacing`, `comma-spacing`, `key-spacing`, `multiline-ternary`, `object-curly-spacing`, `rest-spread-spacing`, `space-before-function-paren` and `spaced-comment`.
- **`@stylistic/no-extra-parens` keeps the parentheses of `(infer M)[]` and `(infer M)['k']`:** TypeScript reads `infer M[]` as `infer (M[])`, and @stylistic 6.0.1, which now checks these type positions, removes them and breaks the code (it did so in 3 files of zod). As with `(type satisfies never);`, veslint differs from ESLint here on purpose.
- `@marcrock22/eslintcf` uses @stylistic 6 too: `list-style` in place of `exp-list-style`, and without the rules 6 deprecates in favor of it (`array-bracket-spacing`, `function-call-argument-newline`, `function-paren-newline`, `object-curly-newline`, `object-curly-spacing`, `object-property-newline`).

## 0.25.2

- **`--fix` stops at a fix that breaks the code:** when the fixes of a pass give code that TypeScript's parser rejects, the file is reported with that error, `Parsing error: …`, and nothing else, and it is not fixed further, as ESLint does. tree-sitter reads some of that code (`type satisfies never;`, a declaration `type satisfies` without `=`; `<T>(x: T) => x` in a `.tsx` file, an unclosed JSX element), and such a fix went on unnoticed. Only the errors the fixes add count: the parser of tsgo 7.1 rejects some code that the one of TypeScript 6.0.3, which ESLint uses, takes (`x < 0 as any ** 2`).
- **`@stylistic/no-extra-parens` keeps the parentheses that make an expression of a statement** that TypeScript would otherwise read as a declaration: `(type satisfies never);`, `(namespace as X);`, and the same with `module`, `global` and `using`. @stylistic removes them and the code no longer parses (`void (type satisfies never);` became that through `@typescript-eslint/no-meaningless-void-operator`); here veslint differs from ESLint on purpose.
- **Fixes:** `unicorn/new-for-builtins` no longer reports the type of `(f as Function)()`, which does not call `Function`.
- **`tests/eval_eslintcf.sh`** runs the whole configuration of `@marcrock22/eslintcf` on real projects (Spider-Byte, zod, recharts and eslintcf itself) with ESLint and with veslint, and compares the findings, what `--fix` leaves and what each fix brings.

## 0.25.1

- **`perfectionist/sort-switch-case`: the cases of a block move together.** When the fix moves a block of cases that fall through (`case a:` `case b: {…}`), its cases stay together and the blank lines between blocks stay where they were. eslint-plugin-perfectionist puts each case in the place of another and can leave a blank line inside the block, which `no-fallthrough` then reports; here veslint fixes otherwise than ESLint on purpose.
- **`--bench`** lists the rules that took the longest (`slowest_rules`, at most 20, with their milliseconds).

## 0.25.0

- **20 more rules of typescript-eslint 8.72.2** (127 in all), the last of the ones `@marcrock22/eslintcf` turns on: `@typescript-eslint/ban-ts-comment`, `@typescript-eslint/ban-tslint-comment`, `@typescript-eslint/default-param-last`, `@typescript-eslint/explicit-function-return-type`, `@typescript-eslint/explicit-member-accessibility`, `@typescript-eslint/explicit-module-boundary-types`, `@typescript-eslint/init-declarations`, `@typescript-eslint/max-params`, `@typescript-eslint/member-ordering`, `@typescript-eslint/method-signature-style`, `@typescript-eslint/no-empty-object-type`, `@typescript-eslint/no-generated-empty-object-type`, `@typescript-eslint/no-invalid-this`, `@typescript-eslint/no-magic-numbers`, `@typescript-eslint/no-non-null-assertion`, `@typescript-eslint/no-redeclare`, `@typescript-eslint/no-restricted-types`, `@typescript-eslint/no-unsafe-enum-assignment`, `@typescript-eslint/parameter-properties`, `@typescript-eslint/prefer-literal-enum-member`. They come with their options, fixes and suggestions, and pass the cases of typescript-eslint's own tests.
- **14 rules of eslint-plugin-perfectionist 5.13.0**, for sorting: `perfectionist/sort-array-includes`, `perfectionist/sort-classes`, `perfectionist/sort-export-attributes`, `perfectionist/sort-exports`, `perfectionist/sort-heritage-clauses`, `perfectionist/sort-import-attributes`, `perfectionist/sort-imports`, `perfectionist/sort-intersection-types`, `perfectionist/sort-maps`, `perfectionist/sort-named-exports`, `perfectionist/sort-named-imports`, `perfectionist/sort-sets`, `perfectionist/sort-switch-case`, `perfectionist/sort-union-types`. They come with their options (groups, custom groups, partitions, newlines, comments above, `settings.perfectionist`), fixes, and pass the 3,278 cases of perfectionist's own tests.
- **The 4 rules of `@marcrock22/eslintcf` itself:** `marcrock/no-newline-if-body-class-empty`, `marcrock/numeric-separators`, `marcrock/prefer-at`, `marcrock/uppercase-first-class-letter`, with the cases of its tests.
- **Sorting as Node sorts:** `localeCompare` (perfectionist's alphabetical order, `@typescript-eslint/switch-exhaustiveness-check`) is the Unicode Collation Algorithm of ICU 78.3, the one of Node, for every string (checked on 964,714 pairs).
- **Options:** the JSON schemas take `exclusiveMinimum` and `exclusiveMaximum`, and a `default` inside `anyOf`/`oneOf`/`not`, as ESLint's ajv does.
- **Faster on files of many tsconfig files:** the state of each TypeScript project is let go after its last file, so the memory stays small and the garbage collector has less to walk (veslint's 1,529 test fixtures, each with its own tsconfig: 2 to 9 times faster per rule, 58 MB instead of 1.2 GB).
- **`--rule` and the configuration:** `--rule <rule>` takes the rule's options from the closest `eslint.config.*` (and its languageOptions, settings and ignores), as the configuration lints the files; `--no-config-lookup` keeps the default options.
- **Fixes:** `@typescript-eslint/naming-convention` no longer reports the keys of import attributes (`with { type: 'json' }`) as properties of an object literal, as ESLint does not.
- **`--rule` and directive comments:** an `eslint-disable` comment for another rule (or for every rule) is no longer reported as unused when only one rule runs, so `--fix --rule` no longer removes it.

## 0.24.1

- **Code read as TypeScript reads it** (it was a syntax error, or read otherwise):
  - A line break ends `return`, `break` and `continue`: `return⏎-a` is `return;` and `-a;` (rules such as `no-unreachable` see the second statement).
  - `namespace Foo` with its `{` on the next line is one declaration.
  - An index signature of a class may be `static`, and an index signature may have several parameters.
  - A mapped type may have no type (`{ [K in T] }`) and white space in `? :`, `-? :` and `+? :`.
  - `export` and `default` on separate lines.

## 0.24.0

- **The other 30 rules of @stylistic/eslint-plugin 5.10.0**, all of the plugin that `@marcrock22/eslintcf` turns on (54 in all): `@stylistic/arrow-parens`, `@stylistic/brace-style`, `@stylistic/comma-dangle`, `@stylistic/comma-style`, `@stylistic/dot-location`, `@stylistic/eol-last`, `@stylistic/exp-jsx-props-style`, `@stylistic/exp-list-style`, `@stylistic/function-call-argument-newline`, `@stylistic/function-paren-newline`, `@stylistic/implicit-arrow-linebreak`, `@stylistic/lines-between-class-members`, `@stylistic/member-delimiter-style`, `@stylistic/multiline-ternary`, `@stylistic/new-parens`, `@stylistic/no-extra-parens`, `@stylistic/no-extra-semi`, `@stylistic/no-floating-decimal`, `@stylistic/no-mixed-spaces-and-tabs`, `@stylistic/no-multi-spaces`, `@stylistic/no-trailing-spaces`, `@stylistic/nonblock-statement-body-position`, `@stylistic/object-curly-newline`, `@stylistic/object-property-newline`, `@stylistic/one-var-declaration-per-line`, `@stylistic/quote-props`, `@stylistic/quotes`, `@stylistic/semi`, `@stylistic/semi-style`, `@stylistic/spaced-comment`. They come with their options and fixes, and pass the cases of @stylistic's own tests.
- **Options:** the JSON schemas of the options have `patternProperties`, as ESLint's ajv; and `Infinity` in an `eslint.config.mjs` (an option of `@stylistic/exp-list-style` and `@stylistic/exp-jsx-props-style`) is taken as ESLint takes it.
- **Fixes:** the `/>` of a JSX element is two tokens, as in typescript-estree.

## 0.23.0

- **24 rules of @stylistic/eslint-plugin 5.10.0**, the first of the plugin, for spacing: `@stylistic/array-bracket-spacing`, `@stylistic/arrow-spacing`, `@stylistic/block-spacing`, `@stylistic/comma-spacing`, `@stylistic/computed-property-spacing`, `@stylistic/function-call-spacing`, `@stylistic/key-spacing`, `@stylistic/keyword-spacing`, `@stylistic/no-whitespace-before-property`, `@stylistic/object-curly-spacing`, `@stylistic/rest-spread-spacing`, `@stylistic/semi-spacing`, `@stylistic/space-before-blocks`, `@stylistic/space-before-function-paren`, `@stylistic/space-in-parens`, `@stylistic/space-infix-ops`, `@stylistic/space-unary-ops`, `@stylistic/switch-colon-spacing`, `@stylistic/template-curly-spacing`, `@stylistic/template-tag-spacing`, `@stylistic/type-annotation-spacing`, `@stylistic/type-generic-spacing`, `@stylistic/type-named-tuple-spacing`, `@stylistic/yield-star-spacing`. They come with their options and fixes, and pass the cases of @stylistic's own tests.
- **VS Code extension:** a quick fix that disables a rule for the entire file (`/* eslint-disable <rule> */` on the first line, after a `#!` line), besides the one for a line. The one for a line adds the rule to the `eslint-disable-next-line` comment already above the line (`// eslint-disable-next-line no-var, eqeqeq`) instead of a second comment on top of it, which would have disabled the rule for that comment and not for the line.
- **Fixes:**
  - The text inside a JSX element is one token, as typescript-estree gives it (JSXText, with its white space), a JSX attribute's string is JSXText and a name in a tag a JSXIdentifier: rules that look at tokens no longer take a `,` or a `(` in JSX text for punctuation.
  - `no-useless-computed-key` leaves abstract fields alone, and `no-unexpected-multiline` a dynamic `import(…)`, as ESLint does.

## 0.22.0

- **11 rules of eslint-plugin-unicorn for modules:** `unicorn/no-anonymous-default-export`, `unicorn/no-named-default`, `unicorn/no-process-exit`, `unicorn/prefer-export-from`, `unicorn/prefer-import-meta-properties`, `unicorn/prefer-json-parse-buffer`, `unicorn/prefer-module`, `unicorn/prefer-node-protocol`, `unicorn/relative-url-style`, `unicorn/require-module-attributes` and `unicorn/require-module-specifiers`. `unicorn/relative-url-style` comes with a port of the WHATWG URL parser (checked against Node's `URL` on 15,931 inputs); hosts with non-ASCII letters are not resolved yet, so they are never reported.
- **14 rules of eslint-plugin-unicorn for functions, classes and objects:** `unicorn/consistent-function-scoping`, `unicorn/isolated-functions`, `unicorn/no-accessor-recursion`, `unicorn/no-keyword-prefix`, `unicorn/no-static-only-class`, `unicorn/no-this-assignment`, `unicorn/no-unreadable-iife`, `unicorn/no-unused-properties`, `unicorn/no-useless-undefined`, `unicorn/prefer-class-fields`, `unicorn/prefer-default-parameters`, `unicorn/prefer-object-from-entries`, `unicorn/prefer-prototype-methods` and `unicorn/prefer-reflect-apply`.
- **`unicorn/better-regex`**, which unicorn 79 removed: it reports nothing, as `unicorn/prefer-json-parse-buffer` (deprecated in unicorn 79).
- They come with their options, fixes and suggestions, and pass the cases of unicorn's own tests.
- **Fixes:**
  - 16 unicorn rules put a `;` before a fix that starts with `[`, `(` or a template after a statement that ends without one (`counter++`), as unicorn 79 does.
  - `export default class {}` and `export default function () {}` end at their `}`, as TypeScript reads them: a line that starts with `(` or `[` after them is another statement.
  - `export * from 'm' with {type: 'json'}` (import attributes after the `from` of an export) is read as TypeScript reads it.
  - `new X!.y()` is `new (X!.y)()`, as TypeScript reads it: the code is analyzed instead of being skipped.
  - `no-invalid-this` reports a `this` that is the default value of a parameter (`function f(a = this)`).
  - `unicorn/isolated-functions` and `unicorn/no-keyword-prefix` accept every option ESLint accepts.

## 0.21.0

- **8 rules of eslint-plugin-unicorn for spreads and redundant calls:** `unicorn/consistent-empty-array-spread`, `unicorn/no-immediate-mutation`, `unicorn/no-useless-collection-argument`, `unicorn/no-useless-fallback-in-spread`, `unicorn/no-useless-iterator-to-array`, `unicorn/no-useless-spread`, `unicorn/prefer-single-call` and `unicorn/prefer-spread`.
- **9 rules of eslint-plugin-unicorn for promises, async code and web APIs:** `unicorn/no-await-expression-member`, `unicorn/no-await-in-promise-methods`, `unicorn/no-invalid-fetch-options`, `unicorn/no-single-promise-in-promise-methods`, `unicorn/no-thenable`, `unicorn/no-unnecessary-await`, `unicorn/no-useless-promise-resolve-reject`, `unicorn/prefer-blob-reading-methods` and `unicorn/prefer-response-static-json`.
- They come with their options, fixes and suggestions, and pass the cases of unicorn's own tests.
- **Fixes:**
  - The unicorn rules use TypeScript's types only when the parser has a program, as unicorn does (`withTypeInformation`): with `projectService: false`, some of them looked at the types all the same.
  - `getStaticValue` reads the value of a shorthand property (`{method}`) as the identifier it is.

## 0.20.0

- **7 rules that `@marcrock22/eslintcf` turns on:** `array-callback-return`, `no-lonely-if`, `no-negated-condition`, `no-throw-literal` and `require-atomic-updates` of ESLint core, and `@typescript-eslint/class-methods-use-this` and `@typescript-eslint/no-explicit-any`. They come with their options, fixes and suggestions, and pass the cases of their own tests.
- **The rules follow ESLint 10.15.0, typescript-eslint 8.72.2 and eslint-plugin-unicorn 79.0.0** (the versions of `@marcrock22/eslintcf` 0.0.1), instead of ESLint 10.6.0, typescript-eslint 8.62.0 and unicorn 64.0.0. 125 ported rules changed in those versions — new checks, messages, fixes and suggestions — and give what the new versions give; every rule passes the cases of its new upstream tests.
- **Renamed and removed rules:** `unicorn/no-array-for-each` is now `unicorn/no-for-each`. `unicorn/no-hex-escape` is deprecated in unicorn 79 and reports nothing.
- **New options:**
  - `preserve-caught-error`: `errorClassNames`.
  - `no-unmodified-loop-condition`: `checkConditionalExpressions`.
  - `@typescript-eslint/await-thenable`: `allowMixedPromiseArrays`.
  - `@typescript-eslint/no-misused-promises`: `checksConditionals: { flagUnions }`.
  - `unicorn/switch-case-braces`: `"single-statement"`.
  - `unicorn/prefer-ternary`: `checkVaryingBase` and `checkComputedMemberAccess`.
  - `unicorn/no-array-callback-reference`: `ignore`.
  - `unicorn/no-unreadable-array-destructuring`: `maximumIgnoredElements`.
- **Changed defaults:** `unicorn/prefer-number-properties` no longer checks `NaN` unless `checkNaN` is set.
- **Types in unicorn's rules:** as unicorn 79 does when the parser has a program, the unicorn rules use TypeScript's types (arrays, strings, numbers, BigInts, sets…).
- **The project service** lints a file from a program whose current directory is the one veslint runs in, as typescript-estree 8.72 does in a single run: `from: "file"` type specifiers are relative to it (with `--fix`, to the directory of the tsconfig, as before); `veslint --server` (the VS Code extension) does the same, so it gives what the command line gives.
- **Directive comments:** `__proto__` is a name like any other in `/* global */` and `/* exported */` comments (@eslint/plugin-kit 0.7.3). A comment that names `@typescript-eslint/no-generated-empty-object-type` or `@typescript-eslint/no-unsafe-enum-assignment` (new in typescript-eslint 8.72) no longer gets "Definition for rule … was not found.".
- **Scope:** as typescript-eslint 8.72's scope manager, a global declared by several of TypeScript's libraries is a type and a value when any of them declares it so (the `lib` of the tsconfig), and the global scope starts at the start of the file.
- **Fixes:**
  - `@typescript-eslint/no-unnecessary-type-assertion` overflowed the stack on a recursive generic type.
  - `prefer-const` takes every `let` declaration of a name declared more than once (TypeScript rejects it, ESLint lints it), as ESLint does: a name declared by a `const` and then by a `let` is reported, and a name declared by two `let`s is reported once for each.
  - `@typescript-eslint/prefer-readonly` and `@typescript-eslint/prefer-return-this-type` warned that a node was not analyzed on a `declare class`.
  - Grammar: after the block of an arrow function and a line break, an operator, template or regular expression starts a new statement, as in TypeScript.
- **Development:** the ESLint processes of `tests/rules/reference.sh` and `cross.sh` lint at most 15 files each (typescript-eslint 8.72 keeps a program per project).

## 0.19.1

- **VS Code extension: the open files are linted again when another file changes.** A problem that came from the types of another file (`@typescript-eslint/no-unsafe-return` on a type made `any` there, say) stayed in the editor after that file was fixed, until the file was edited, though the command line no longer gave it. Now, when a file changes (as you type, when it is saved, or on disk), the other open files of its folder are linted again after it: those on screen at once, the others when they are shown.

## 0.19.0

- **8 rules of eslint-plugin-unicorn for array lengths and indexes:** `unicorn/consistent-existence-index-check`, `unicorn/explicit-length-check`, `unicorn/no-unnecessary-array-flat-depth`, `unicorn/no-unnecessary-array-splice-count`, `unicorn/no-unnecessary-slice-end`, `unicorn/no-unreadable-array-destructuring`, `unicorn/no-useless-length-check` and `unicorn/prefer-set-size`. They come with their options, fixes and suggestions, and pass the cases of unicorn's own tests.

## 0.18.0

- **12 rules of eslint-plugin-unicorn for array methods and callbacks:** `unicorn/no-array-callback-reference`, `unicorn/no-array-for-each`, `unicorn/no-array-method-this-argument`, `unicorn/no-array-reverse`, `unicorn/no-array-sort`, `unicorn/no-new-array`, `unicorn/prefer-array-flat`, `unicorn/prefer-array-flat-map`, `unicorn/prefer-array-index-of`, `unicorn/prefer-array-some`, `unicorn/prefer-negative-index` and `unicorn/require-array-join-separator`. They come with their options, fixes and suggestions, and pass the cases of unicorn's own tests.

## 0.17.0

- **5 rules of eslint-plugin-unicorn for math and coercion:** `unicorn/prefer-math-min-max`, `unicorn/prefer-math-trunc`, `unicorn/prefer-modern-math-apis`, `unicorn/prefer-native-coercion-functions` and `unicorn/require-number-to-fixed-digits-argument`. They come with their fixes and suggestions, and pass the cases of unicorn's own tests.
- **Development:** `tests/rules/reference.sh` and `tests/rules/cross.sh` run ESLint in parallel (`JOBS`, the CPUs by default).

## 0.16.0

- **13 rules of eslint-plugin-unicorn for strings and numbers:** `unicorn/consistent-template-literal-escape`, `unicorn/escape-case`, `unicorn/no-console-spaces`, `unicorn/no-hex-escape`, `unicorn/no-zero-fractions`, `unicorn/prefer-bigint-literals`, `unicorn/prefer-code-point`, `unicorn/prefer-number-properties`, `unicorn/prefer-string-raw`, `unicorn/prefer-string-replace-all`, `unicorn/prefer-string-slice`, `unicorn/prefer-string-trim-start-end` and `unicorn/text-encoding-identifier-case`. They come with their options, fixes and suggestions, and pass the cases of unicorn's own tests.
- **Fix (grammar):** a number that starts with a dot at the start of a line (`a⏎.5`) continued the statement before it, where JavaScript ends that statement.

## 0.15.0

- **12 rules of eslint-plugin-unicorn for errors and built-ins:** `unicorn/consistent-assert`, `unicorn/consistent-date-clone`, `unicorn/custom-error-definition`, `unicorn/error-message`, `unicorn/new-for-builtins`, `unicorn/no-instanceof-builtins`, `unicorn/no-new-buffer`, `unicorn/no-useless-error-capture-stack-trace`, `unicorn/prefer-date-now`, `unicorn/prefer-structured-clone`, `unicorn/prefer-type-error` and `unicorn/throw-new-error`. They come with their options, fixes and suggestions, and pass the cases of unicorn's own tests.
- **Fix (grammar):** `new` at the end of a line (`return new⏎Foo()`, or with a comment after `new`) was read as a name, which ended the statement there. Two cases of typescript-eslint's own tests that were listed as known differences now pass.

## 0.14.0

- **12 rules of eslint-plugin-unicorn for conditions and switches:** `unicorn/no-lonely-if`, `unicorn/no-negated-condition`, `unicorn/no-negation-in-equality-check`, `unicorn/no-nested-ternary`, `unicorn/no-typeof-undefined`, `unicorn/no-useless-switch-case`, `unicorn/prefer-logical-operator-over-ternary`, `unicorn/prefer-simple-condition-first`, `unicorn/prefer-switch`, `unicorn/prefer-ternary`, `unicorn/switch-case-braces` and `unicorn/switch-case-break-position`. They come with their options, fixes and suggestions, and pass the cases of unicorn's own tests.
- **Rule options:** the `minimum` and `maximum` keywords of a rule's schema are now validated, as ESLint does.
- **The README** is shorter: install, usage, configuration and the list of supported rules.
- **Development:** `make test` runs its slow checks in parallel (`JOBS`, the CPUs by default): about 18 minutes instead of 45 on four CPUs.

## 0.13.0

- **The VS Code extension is on the Visual Studio Marketplace** as `MARCROCK22.veslint`, with the veslint logo. A `.vsix` installed from an earlier release has the identifier `veslint.veslint`: uninstall it, so that only one runs.
- **`veslint: Update veslint`** downloads the latest release for Linux x64 or Windows x64, with the TypeScript 7 compiler it runs, into the extension's storage, and lints with it from then on (unless `veslint.path` is set). When the extension cannot run veslint, it offers to download it.
- **Update notice:** at most once a day, the extension looks for a newer release and asks whether to install it, with `Update`, `Release Notes` or `Skip This Version`. Nothing is installed without asking; `veslint.checkForUpdates` turns the check off.
- **`veslint --version`** prints the version.
- The text of each GitHub release is its section of this changelog.

## 0.12.0

- **Where each problem ends.** Every rule now ends its report where ESLint's does (ESLint's `endLine` and `endColumn`): `--fixes` gives the end of each problem, and the VS Code extension underlines the same range as ESLint. For example, `restrict-template-expressions` on `${track.info.uri}` underlines `track.info.uri`, not only `track`. Problems ESLint gives no end, such as unused directives, have none.
- Every rule's fixtures now check the ends against ESLint, and so do the upstream tests of typescript-eslint, ESLint and @slipher/eslint-plugin.

## 0.11.1

- **Fix (grammar):** a member named `in` or `instanceof` at the start of a line, with no `;` before it, was read as the operator. Types generated by Prisma 6 (`commonInputTypes.ts` with `in?: string[]`) gave syntax errors and were partly left unanalyzed.

## 0.11.0

- **17 rules of ESLint core:**
  - Code paths: `constructor-super`, `getter-return`, `no-fallthrough`, `no-this-before-super`, `no-unreachable`, `no-unreachable-loop`, `no-useless-assignment` and `no-useless-return`.
  - Others: `no-constructor-return`, `no-promise-executor-return`, `no-invalid-this`, `no-restricted-exports`, `no-restricted-globals`, `no-restricted-imports`, `no-restricted-properties`, `no-restricted-syntax` and `no-warning-comments`.
- **`veslint .` and `veslint <dir>`** lint the TypeScript files of a directory as `eslint .` does, leaving out what the ESLint configuration ignores. Without `--config` or `--rule`, the closest `eslint.config.*` is used.
- **`--summary`** prints a table of the rules that reported problems (problems, errors, warnings, files) instead of a line per problem.
- **Fixes:**
  - `seyfert/no-deep-imports` keeps the quotes of the import in its fix.
  - The `pattern` keyword is now applied when rule options are validated.
  - `no-useless-assignment` skips what `@typescript-eslint/naming-convention` marks as used, as ESLint does when both run.

## 0.10.0

- **9 rules of ESLint core for regular expressions:** `no-control-regex`, `no-div-regex`, `no-empty-character-class`, `no-invalid-regexp`, `no-misleading-character-class`, `no-regex-spaces`, `no-useless-backreference`, `no-useless-escape` and `prefer-regex-literals`.

## 0.9.0

- **10 rules of ESLint core for declarations and loops:** `no-var`, `prefer-const`, `vars-on-top`, `sort-vars`, `strict`, `no-inner-declarations`, `no-lone-blocks`, `no-loop-func`, `no-implicit-globals` and `no-unmodified-loop-condition`.
- **Fix:** options of ESLint core rules past their defaults were lost every other one.

## 0.8.0

- **12 rules of ESLint core for bindings:** `no-class-assign`, `no-const-assign`, `no-ex-assign`, `no-func-assign`, `no-global-assign`, `no-import-assign`, `no-label-var`, `no-shadow-restricted-names`, `no-unassigned-vars`, `no-delete-var`, `block-scoped-var` and `consistent-this`.

## 0.7.0

- **11 rules of ESLint core for globals and properties:** `no-extend-native`, `no-implied-eval`, `no-caller`, `no-iterator`, `no-proto`, `no-script-url`, `no-prototype-builtins`, `prefer-object-has-own`, `prefer-object-spread`, `dot-notation` and `preserve-caught-error`.

## 0.6.0

- **13 rules of ESLint core for calls and constructors:** `no-new`, `no-new-func`, `no-new-wrappers`, `no-new-native-nonconstructor`, `no-obj-calls`, `no-object-constructor`, `no-async-promise-executor`, `no-extra-bind`, `no-useless-call`, `prefer-spread`, `prefer-rest-params`, `symbol-description` and `radix`.

## 0.5.0

- **12 rules of ESLint core for literals and strings:** `no-loss-of-precision`, `no-nonoctal-decimal-escape`, `no-octal`, `no-octal-escape`, `prefer-numeric-literals`, `no-multi-str`, `no-template-curly-in-string`, `no-useless-concat`, `prefer-template`, `no-irregular-whitespace`, `unicode-bom` and `no-sparse-arrays`.

## 0.4.0

- **11 rules of ESLint core for operators and equality:** `eqeqeq`, `yoda`, `no-eq-null`, `no-extra-boolean-cast`, `no-implicit-coercion`, `logical-assignment-operators`, `operator-assignment`, `prefer-exponentiation-operator`, `no-sequences`, `no-return-assign` and `no-unexpected-multiline`.
- **Fix:** `@typescript-eslint/no-unnecessary-condition` on the left side of `??` (`!!a ?? b`).

## 0.3.0

- **13 rules of ESLint core for functions, classes and objects:** `arrow-body-style`, `prefer-arrow-callback`, `func-name-matching`, `func-names`, `grouped-accessor-pairs`, `no-setter-return`, `no-dupe-args`, `no-dupe-keys`, `no-empty-pattern`, `no-useless-rename`, `no-useless-computed-key`, `object-shorthand` and `require-yield`.
- **Fix:** decorators start a class member, auto-accessors are not class fields, and overloads count as methods.

## 0.2.0

- **13 rules of ESLint core for statements and blocks:** `curly`, `no-else-return`, `no-empty`, `no-empty-static-block`, `default-case-last`, `no-case-declarations`, `no-labels`, `no-extra-label`, `no-unused-labels`, `no-with`, `no-debugger`, `no-unsafe-finally` and `no-useless-catch`.
- **Fix:** options of ESLint core rules past their defaults are kept.

## 0.1.0

- **13 rules of ESLint core for comparisons and conditions:** `no-compare-neg-zero`, `use-isnan`, `valid-typeof`, `no-dupe-else-if`, `no-duplicate-case`, `no-self-compare`, `no-self-assign`, `no-unsafe-negation`, `no-unsafe-optional-chaining`, `no-cond-assign`, `for-direction`, `no-constant-condition` and `no-constant-binary-expression`.
- **Fix:** `@typescript-eslint/no-unnecessary-condition` on a comparison with a negated operand (`!1 < 2`).

## 0.0.2

- **Faster while typing:**
  - The server reads requests on a thread of its own and gives up a lint when a newer one for the same file arrives.
  - The extension sends a lint without waiting for the answer to the one before.
- **Faster constant evaluation**, and less garbage collection on large files.

## 0.0.1

- First release.
- 105 typescript-eslint rules and the 15 `seyfert/*` rules of @slipher/eslint-plugin, with the same messages, fixes and suggestions.
- ESLint's directive comments and configuration files.
- A server mode (`--server`) and the VS Code extension.
- Linux x64 and Windows x64.
