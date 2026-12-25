<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/veslint-logo-dark.svg">
    <img alt="veslint" src="assets/veslint-logo.svg" height="72">
  </picture>
</p>
<p align="center">A TypeScript linter in V that talks to TypeScript 7 (<code>tsc --api</code>) directly</p>

# veslint

veslint lints TypeScript and CSS with ESLint's rules, without ESLint. It parses the code and gets its types with the native TypeScript 7 compiler linked into veslint itself, and needs no JavaScript runtime to lint.

- **Same results as ESLint.** The rules of ESLint, typescript-eslint, eslint-plugin-unicorn, @stylistic/eslint-plugin, eslint-plugin-perfectionist, @eslint-community/eslint-plugin-eslint-comments, eslint-plugin-promise, eslint-plugin-regexp, eslint-plugin-import-x, eslint-plugin-react, eslint-plugin-react-hooks, eslint-plugin-jsx-a11y, @eslint/css and @slipher/eslint-plugin are ported to V. They report the same problems, with the same messages, positions, fixes and suggestions.
- **Your ESLint configuration.** veslint reads `eslint.config.*`, the directive comments (`// eslint-disable-next-line`, `/* eslint rule: … */`, `/* global */`) and rule options. A rule it does not have yet is skipped with a warning.
- **Fast.** 7 to 18 times faster than ESLint on whole projects with the same results, and faster than ESLint and oxlint at re-linting a file with type-aware rules as you type (see [Speed](#speed)).
- **An editor extension** for VS Code shows the problems as you type, with quick fixes.

## Speed

![The 23 type-aware rules of recommendedTypeChecked, on the command line](docs/bench/typed.svg)

![The 23 type-aware rules of recommendedTypeChecked, in the editor](docs/bench/editor-typed.svg)

- **Against ESLint** (with typescript-eslint), veslint reports exactly the same problems, 7 to 18 times faster on whole projects, with less memory in every case.
- **In the editor**, with type-aware rules, veslint is faster than ESLint and oxlint on every project measured, at re-linting a file after an edit and at its first lint; Biome has 3 of the 23 rules, so it is left out. Without types, its first lint of a file is the fastest on every project, and re-linting a file after an edit is the fastest on zod and level with oxlint on the TypeScript compiler (108 ms and 106 ms).
- **On the command line**, veslint is faster than oxlint with no-floating-promises on every project. With the 23 type-aware rules it is faster on recharts, level on zod (1.76 s and 1.80 s) and slower on the TypeScript compiler, and without types oxlint is faster on every project. Without types veslint is faster than Biome on zod and the TypeScript compiler, and Biome on recharts. Neither reports the same problems as ESLint: the charts and the table say how many of ESLint's problems each one finds.

<details>
<summary>The other charts: <code>no-floating-promises</code> alone, and rules without types</summary>

![no-floating-promises, on the command line](docs/bench/floating.svg)

![Rules without types, on the command line](docs/bench/syntactic.svg)

![Rules without types, in the editor](docs/bench/editor-syntactic.svg)

</details>

<details>
<summary>Every measure</summary>

**56 rules of @eslint/js and typescript-eslint recommended**

| Project | Tool | Time | CPU time | Memory | Problems | Same as ESLint | Editor: first lint | Editor: after an edit |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| zod | ESLint | 4.1 s ± 0.06 s | 8.1 s | 460 MiB | 972 | — | 1583 ms | 327 ms |
| zod | **veslint** | 0.26 s ± 0.00 s | 0.81 s | 141 MiB | 972 | 972 of 972 | 64 ms | 39 ms |
| zod | oxlint | 0.08 s ± 0.00 s | 0.15 s | 124 MiB | 924 | 895 of 972 | 150 ms | 104 ms |
| zod | Biome | 0.43 s ± 0.01 s | 0.89 s | 209 MiB | 941 | 887 of 972 | 156 ms | 352 ms |
| recharts | ESLint | 4.3 s ± 0.12 s | 8.7 s | 459 MiB | 380 | — | 1143 ms | 132 ms |
| recharts | **veslint** | 0.30 s ± 0.00 s | 0.96 s | 152 MiB | 380 | 380 of 380 | 46 ms | 19 ms |
| recharts | oxlint | 0.08 s ± 0.00 s | 0.15 s | 112 MiB | 362 | 331 of 380 | 101 ms | 3.2 ms |
| recharts | Biome | 0.27 s ± 0.00 s | 0.77 s | 133 MiB | 375 | 362 of 380 | 133 ms | 305 ms |
| TypeScript compiler | ESLint | 24 s ± 0.27 s | 43 s | 1,555 MiB | 1,330 | — | 2009 ms | 632 ms |
| TypeScript compiler | **veslint** | 1.7 s ± 0.02 s | 5.9 s | 371 MiB | 1,330 | 1,330 of 1,330 | 147 ms | 108 ms |
| TypeScript compiler | oxlint | 0.38 s ± 0.00 s | 0.78 s | 188 MiB | 1,012 | 957 of 1,330 | 179 ms | 106 ms |
| TypeScript compiler | Biome | 1.9 s ± 0.01 s | 6.0 s | 513 MiB | 1,288 | 879 of 1,330 | 519 ms | 405 ms |

**no-floating-promises**

| Project | Tool | Time | CPU time | Memory | Problems | Same as ESLint | Editor: first lint | Editor: after an edit |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| zod | ESLint | 6.1 s ± 0.04 s | 12 s | 798 MiB | 1 | — | — | — |
| zod | **veslint** | 0.42 s ± 0.02 s | 1.1 s | 214 MiB | 1 | 1 of 1 | — | — |
| zod | oxlint | 0.60 s ± 0.02 s | 1.8 s | 305 MiB | 1 | 1 of 1 | — | — |
| zod | Biome | 0.46 s ± 0.00 s | 1.5 s | 174 MiB | 1 | 1 of 1 | — | — |
| recharts | ESLint | 7.8 s ± 0.05 s | 16 s | 957 MiB | 0 | — | — | — |
| recharts | **veslint** | 0.54 s ± 0.06 s | 1.6 s | 252 MiB | 0 | 0 of 0 | — | — |
| recharts | oxlint | 0.70 s ± 0.01 s | 2.4 s | 336 MiB | 0 | 0 of 0 | — | — |
| recharts | Biome | 0.45 s ± 0.01 s | 1.5 s | 171 MiB | 0 | 0 of 0 | — | — |
| TypeScript compiler | ESLint | 32 s ± 0.14 s | 61 s | 1,890 MiB | 2 | — | — | — |
| TypeScript compiler | **veslint** | 1.7 s ± 0.01 s | 6.2 s | 666 MiB | 2 | 2 of 2 | — | — |
| TypeScript compiler | oxlint | 1.9 s ± 0.19 s | 6.8 s | 690 MiB | 2 | 2 of 2 | — | — |
| TypeScript compiler | Biome | 3.0 s ± 0.01 s | 12 s | 430 MiB | 2 | 2 of 2 | — | — |

**the 23 type-aware rules of recommendedTypeChecked**

| Project | Tool | Time | CPU time | Memory | Problems | Same as ESLint | Editor: first lint | Editor: after an edit |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| zod | ESLint | 14 s ± 0.18 s | 24 s | 1,020 MiB | 1,376 | — | 3782 ms | 1105 ms |
| zod | **veslint** | 1.8 s ± 0.02 s | 5.3 s | 460 MiB | 1,376 | 1,376 of 1,376 | 382 ms | 227 ms |
| zod | oxlint | 1.8 s ± 0.02 s | 5.3 s | 470 MiB | 1,357 | 1,304 of 1,376 | 489 ms | 452 ms |
| recharts | ESLint | 23 s ± 1.4 s | 39 s | 1,260 MiB | 175 | — | 5074 ms | 1204 ms |
| recharts | **veslint** | 3.4 s ± 0.07 s | 13 s | 868 MiB | 175 | 175 of 175 | 448 ms | 243 ms |
| recharts | oxlint | 4.5 s ± 0.09 s | 14 s | 873 MiB | 175 | 168 of 175 | 643 ms | 538 ms |
| TypeScript compiler | ESLint | 72 s ± 0.64 s | 115 s | 2,020 MiB | 3,790 | — | 8721 ms | 2489 ms |
| TypeScript compiler | **veslint** | 8.2 s ± 0.09 s | 31 s | 1,714 MiB | 3,790 | 3,790 of 3,790 | 1190 ms | 563 ms |
| TypeScript compiler | oxlint | 6.5 s ± 0.15 s | 24 s | 1,157 MiB | 3,784 | 2,980 of 3,790 | 1675 ms | 1550 ms |

</details>

<details>
<summary>How it was measured</summary>

`tests/bench/run.sh` (2026-12-14, `docs/bench/results.json`) on an Intel Core i3-4150T (2 cores, 4 threads, 12 GB, Linux), with veslint after 0.51.0, with its 1,104 rules (TypeScript 7.1.0-beta), ESLint 10.15.0 with typescript-eslint 8.72.2 and TypeScript 6.0.3, oxlint 1.94.0 with oxlint-tsgolint 7.0.2007, and Biome 2.6.8.

- **Projects:** zod, recharts and the TypeScript compiler's sources, each linted with one `tsconfig.json`, the same files for every tool.
- **Rules:**
  - the 23 rules of typescript-eslint's `recommendedTypeChecked` that need types (Biome has 3 of them, so it is left out);
  - `no-floating-promises` alone (Biome's `noFloatingPromises` infers types itself, without TypeScript);
  - the 56 rules of `@eslint/js` and typescript-eslint `recommended` that every tool has (Biome's names from `biome migrate eslint`).
- **Command line:** hyperfine, 5 runs after a warmup, each tool with its default threads. ESLint and veslint read the same `eslint.config.mjs`.
- **Editor:** each tool's long-lived process opens one large file and re-lints it after each of 10 edits of unsaved text: `veslint --server`, ESLint kept alive as its VS Code extension keeps it, `oxlint --lsp` and `biome lsp-proxy`.
- **Memory:** the peak of all the processes of a run (veslint and oxlint each run two).
- **Same as ESLint:** the problems at the same place for the same rule.

</details>

## Install

### VS Code

Install **veslint** from the Visual Studio Marketplace (`MARCROCK22.veslint`), then run **veslint: Update veslint** from the command palette. It downloads veslint for your platform and keeps it up to date: once a day at most it asks whether to install a newer release. See [the extension's README](editors/vscode/README.md) for its settings.

### Command line

Download the archive of your platform from the [releases](https://github.com/MARCROCK22/veslint/releases) (`veslint-<version>-linux-x64.tar.gz`, `-linux-arm64`, `-darwin-arm64`, `-darwin-x64`, `-win32-x64.zip`; on Alpine, `-linux-x64-musl` or `-linux-arm64-musl`) and unpack it anywhere. It contains the `veslint` binary and the TypeScript 7 compiler it uses; keep them together. `veslint --version` prints the version.

### npm

```sh
npm install --save-dev @marcrock22/veslint   # or: bun add -d, pnpm add -D, yarn add -D
npx veslint .
```

It installs the `veslint` command with the binary of your platform and the TypeScript 7 compiler it uses. `npm install --global @marcrock22/veslint` puts `veslint` in your `PATH`.

veslint runs on **Linux** (x64 and arm64, with glibc or, as Alpine, with musl), **macOS** (arm64 and x64) and **Windows x64**. On other platforms, [build it from source](#building-from-source).

## Quick start

```sh
veslint .                          # lint the TypeScript files of the project with its eslint.config.*
veslint src --fix                  # apply the fixes, and print what is left
veslint . --summary                # a table of the rules that report problems
veslint --rule @typescript-eslint/no-floating-promises src/index.ts
```

Each problem is one line: `path:line:column`, the rule, its `messageId` and the message, separated by tabs, and `warning` at the end when its rule is set to `warn` (see [the line format](#the-line-format)).

```
src/index.ts:12:3	@typescript-eslint/no-floating-promises	floatingVoid	Promises must be awaited, end with a call to .catch, end with a call to .then with a rejection handler or be explicitly marked as ignored with the `void` operator.
```

## Command line

```
veslint <file.ts | directory>... [--config <file>] [--rule <rule> [--no-config-lookup]] [--project <tsconfig.json>] [--fix] [--fixes | --summary]
```

| Option | What it does |
|---|---|
| `<directory>` | Lints the `.ts`, `.mts`, `.cts`, `.tsx`, `.vue` and `.svelte` files under it, and the `.css` files when the configuration lints them, as `eslint .` does: `node_modules`, `.git` and what the configuration ignores are left out. |
| `<file.ts>` | Lints that file. JavaScript files are not linted: veslint only reads TypeScript. |
| `<file.vue>` | Lints the TypeScript script of a Vue file (`<script lang="ts">` and `<script setup lang="ts">`) and, with the `vue/*` rules, its template, as ESLint does with vue-eslint-parser and typescript-eslint's parser: the rules see the script with the positions of the file, and the types are those typescript-eslint gives with `extraFileExtensions: ['.vue']`. JSX is read as typescript-estree reads it there: only with `parserOptions.ecmaFeatures.jsx`, whatever the `lang` (`lang="tsx"` alone is TypeScript without JSX), and in the template's expressions but not in the script when the parser has a program (`project`, `projectService`). A script TypeScript cannot parse is ESLint's fatal `Parsing error`, at the place vue-eslint-parser gives. A Vue file whose script is JavaScript is skipped with a warning. |
| `<file.svelte>` | Lints the TypeScript script of a Svelte file (`<script lang="ts">`, `<script module lang="ts">`) and the `.svelte.ts` modules, as ESLint does with svelte-eslint-parser and typescript-eslint's parser: runes, stores (`$store`), `$:` statements, props and generics as svelte-eslint-parser models them, and the types typescript-eslint gives with `extraFileExtensions: ['.svelte']`. JSX is read as svelte-eslint-parser and typescript-estree read it: only with `parserOptions.ecmaFeatures.jsx`, whatever the `lang` (`lang="tsx"` is TypeScript), in the script and the template's expressions, and the parse of its virtual code is TypeScript when the parser has a program (`project`, `projectService`); the template's expressions are the Svelte compiler's, which never takes JSX. A Svelte file whose script is JavaScript is not linted (with a warning). With the `svelte/*` rules (all 86 of eslint-plugin-svelte's), its template and `<style>` too. `svelte.config.js` is read as svelte-eslint-parser reads it, statically (without running it: its `compilerOptions.runes` and `kit.files` when they are literals, `const`s or object literals), unless `parserOptions.svelteConfig` is given; the parse and the rules follow its `runes` after `parserOptions.svelteFeatures.runes` and `<svelte:options runes>`, as svelte-eslint-parser does. A `runes` function in the `parserOptions.svelteConfig` of an `eslint.config.*` is called for each Svelte file with its path, as svelte-eslint-parser and eslint-plugin-svelte call it (the resolved configuration keeps what it gave for each file); in `svelte.config.js` it is not, as svelte-eslint-parser does not run that file. |
| `<file.css>` | Lints a stylesheet with the `css/*` rules, as ESLint does with the language of @eslint/css: with an `eslint.config.*` that gives the file `language: "css/css"` (whatever name the plugin has there), with a JSON that turns on `css/*` rules, or with `--rule css/<rule>`. `languageOptions.tolerant` and `customSyntax` (as data) work, and so do the comments `/* eslint css/x: … */` and `/* eslint-disable … */`. A syntax error is ESLint's fatal `Parsing error`. |
| `--config <file>` | The configuration (see below). Without it and without `--rule`, a directory is linted with the closest `eslint.config.*`. |
| `--rule <rule>` | Lints with one rule, named as in ESLint: `no-var`, `@typescript-eslint/await-thenable`. Its options, and the files it lints, are the ones the closest `eslint.config.*` gives it (on with its default options when the configuration has it off); without a configuration, its default options. Directive comments for other rules are left alone: they are never reported as unused, and `--fix` keeps them. |
| `--no-config-lookup` | With `--rule`: the rule's default options, without looking for an `eslint.config.*`. |
| `--project <tsconfig.json>` | The tsconfig to use. Without it, the one the configuration names in `parserOptions.project`, or the closest `tsconfig.json`. |
| `--fix` | Applies the fixes and rewrites the files, like `eslint --fix`, and prints the problems that remain. |
| `--fixes` | Prints each problem with its fix, its suggestions and where it ends. |
| `--summary` | Instead of a line per problem, a table of the rules that reported problems: how many, errors, warnings and files. |
| `--print-config` | Prints the configuration resolved for the files, a JSON that `--config` reads without running JavaScript. |
| `--server` | A process for editors that stays alive between lints (the VS Code extension uses it). |
| `--version` | Prints the version. |

### The line format

Each problem is one line of fields separated by tabs:

```
path:line:column  rule  messageId  message  [fix  start  end  text]  [suggestion  messageId  message  start  end  text]...  [end  line  column]  [warning]
```

- Lines and columns start at 1, and columns count UTF-16 units, as ESLint's do.
- A problem that is not of a rule (an unused directive comment, a configuration or parse error) has the rule `eslint` and `fatal`, `error` or `warning` in the place of the `messageId`.
- `fix`, `suggestion` and `end` come only with `--fixes` (and from `--server` when a request asks for them): the fix, each suggestion (a range in UTF-16 units from the start of the text, without the BOM, and the text that replaces it) and where the problem ends (ESLint's `endLine` and `endColumn`).
- **`warning`**, the last field, marks a problem of severity 1: a rule set to `"warn"` (or `1`), or an unused directive reported as a warning. A problem without it is an error; only errors make the exit code 1.
- In a message or a text, a backslash, a line feed, a carriage return and a tab are written `\\`, `\n`, `\r` and `\t`, so no field contains a tab and the fields can be counted.

With files and neither `--config` nor `--rule`, veslint prints the type TypeScript infers for each declared name, a mode for debugging.

The exit code is 0 when there are no problems, 1 when there are (warnings do not count, as in ESLint) or veslint failed, and 2 for a usage error.

Environment variables: `VESLINT_CPUS` (how many CPUs veslint and the compiler use: by default all of them, and 2 for `--server` or with `VESLINT_TSGO=process`; 0 for all. A run lints its files on that many threads when it has at least 8 files per thread; with the compiler linked into veslint the threads share its program and each has its own type checker, whose types make memory grow with them), `VESLINT_TSGO` (`process` runs the TypeScript compiler of the npm package as a separate process instead of the one linked into veslint), `VESLINT_TIMEOUT_MS` (with `VESLINT_TSGO=process`: how long to wait for each answer of the compiler, 30000 by default) `VESLINT_CONFIG_CACHE` (`0` resolves the `eslint.config.*` again on every run, see [Configuration](#configuration)) and `VESLINT_PARSER` (`tree-sitter` parses with tree-sitter's grammar, the parser veslint used before, instead of TypeScript's: the TypeScript files, the scripts and template expressions of `.vue` and `.svelte` files, and what `veslint --server` lints; with it, `veslint --server` parses an edit from the tree of the file's last text, tree-sitter's incremental parse, where TypeScript's parser parses each text again).

## Configuration

`--config` takes one of these:

- **An ESLint configuration** (`eslint.config.js`, `.mjs`, `.cjs`, `.ts`, `.mts`, `.cts`). It is JavaScript, so veslint asks your project's own ESLint to resolve it, which needs [`bun`](https://bun.sh) and ESLint installed in the project. `files`, `ignores`, rules per folder, `linterOptions` and `languageOptions` work as in ESLint.

  Resolving it loads ESLint and every plugin, often more than a second, so veslint saves what ESLint resolved in `node_modules/.cache/veslint` (the closest `node_modules`) and uses it again until something it came from changes: the configuration, a file or module it reads (including the plugins), an environment variable it reads, the files to lint, or the `eslint.config.*` that applies to a folder; `veslint --server` also takes the files of a request out of a saved resolution of more files (a run on the project), since ESLint resolves each file on its own. `VESLINT_CONFIG_CACHE=0` turns that off.
- **The resolved configuration** that `--print-config` prints. It needs neither `bun` nor ESLint: save it once and lint with it. The paths in it are relative to its own folder, so save it inside the project, at the place you ran `--print-config` from or above it, for example next to the `eslint.config.*` (`veslint --print-config . > veslint.json`). Saved elsewhere, its files are not found.
- **A JSON with a `rules` section**, like the output of `eslint --print-config`:

  ```json
  {
    "$schema": "./node_modules/@marcrock22/veslint/schema.json",
    "ignores": ["dist/", "src/generated/", "**/*.gen.ts"],
    "rules": {"@typescript-eslint/no-floating-promises": "error", "eqeqeq": ["warn", "smart"]},
    "overrides": [
      {"files": ["**/*.test.ts"], "rules": {"@typescript-eslint/no-floating-promises": "off"}}
    ]
  }
  ```

  `ignores` has the patterns of an `eslint.config.*`, relative to the folder of the JSON, and needs neither `bun` nor ESLint. Each object of `overrides` has `rules`, `languageOptions`, `linterOptions` and `settings` for its `files` (without its `ignores`), merged over the rest in order, as the objects of an `eslint.config.*` are. veslint warns about a section it does not read. With `$schema`, editors complete and check the rules and their options, and show what each rule does; without the npm package, use `https://unpkg.com/@marcrock22/veslint/schema.json`.

Rule options are validated like ESLint validates them, with the same error messages. Rules veslint does not have are skipped with a warning that names them.

Directive comments work as in ESLint 10: `eslint-disable`, `eslint-enable`, `eslint-disable-line` and `eslint-disable-next-line` (with a `-- reason` or not), `/* eslint rule: value */`, `/* global name */` and `/* exported name */`. Unused `eslint-disable` comments are reported, with a fix that removes them.

## Rules

veslint has **1,146 rules**, each with all its options, fixes and suggestions:

<details>
<summary><b>ESLint 10.17.0</b>: 139 rules</summary>

`array-callback-return`, `arrow-body-style`, `block-scoped-var`, `consistent-this`, `constructor-super`, `curly`, `default-case-last`, `dot-notation`, `eqeqeq`, `for-direction`, `func-name-matching`, `func-names`, `getter-return`, `grouped-accessor-pairs`, `logical-assignment-operators`, `no-async-promise-executor`, `no-caller`, `no-case-declarations`, `no-class-assign`, `no-compare-neg-zero`, `no-cond-assign`, `no-const-assign`, `no-constant-binary-expression`, `no-constant-condition`, `no-constructor-return`, `no-control-regex`, `no-debugger`, `no-delete-var`, `no-div-regex`, `no-dupe-args`, `no-dupe-else-if`, `no-dupe-keys`, `no-duplicate-case`, `no-else-return`, `no-empty`, `no-empty-character-class`, `no-empty-pattern`, `no-empty-static-block`, `no-eq-null`, `no-ex-assign`, `no-extend-native`, `no-extra-bind`, `no-extra-boolean-cast`, `no-extra-label`, `no-fallthrough`, `no-func-assign`, `no-global-assign`, `no-implicit-coercion`, `no-implicit-globals`, `no-implied-eval`, `no-import-assign`, `no-inner-declarations`, `no-invalid-regexp`, `no-invalid-this`, `no-irregular-whitespace`, `no-iterator`, `no-label-var`, `no-labels`, `no-lone-blocks`, `no-lonely-if`, `no-loop-func`, `no-loss-of-precision`, `no-misleading-character-class`, `no-multi-str`, `no-negated-condition`, `no-new`, `no-new-func`, `no-new-native-nonconstructor`, `no-new-wrappers`, `no-nonoctal-decimal-escape`, `no-obj-calls`, `no-object-constructor`, `no-octal`, `no-octal-escape`, `no-promise-executor-return`, `no-proto`, `no-prototype-builtins`, `no-regex-spaces`, `no-restricted-exports`, `no-restricted-globals`, `no-restricted-imports`, `no-restricted-properties`, `no-restricted-syntax`, `no-return-assign`, `no-script-url`, `no-self-assign`, `no-self-compare`, `no-sequences`, `no-setter-return`, `no-shadow-restricted-names`, `no-sparse-arrays`, `no-template-curly-in-string`, `no-this-before-super`, `no-throw-literal`, `no-unassigned-vars`, `no-unexpected-multiline`, `no-unmodified-loop-condition`, `no-unreachable`, `no-unreachable-loop`, `no-unsafe-finally`, `no-unsafe-negation`, `no-unsafe-optional-chaining`, `no-unused-labels`, `no-useless-assignment`, `no-useless-backreference`, `no-useless-call`, `no-useless-catch`, `no-useless-computed-key`, `no-useless-concat`, `no-useless-escape`, `no-useless-rename`, `no-useless-return`, `no-var`, `no-warning-comments`, `no-with`, `object-shorthand`, `operator-assignment`, `prefer-arrow-callback`, `prefer-const`, `prefer-exponentiation-operator`, `prefer-numeric-literals`, `prefer-object-has-own`, `prefer-object-spread`, `prefer-regex-literals`, `prefer-rest-params`, `prefer-spread`, `prefer-template`, `preserve-caught-error`, `radix`, `require-atomic-updates`, `require-yield`, `sort-vars`, `strict`, `symbol-description`, `unicode-bom`, `use-isnan`, `valid-typeof`, `vars-on-top`, `yoda`

</details>

<details>
<summary><b>typescript-eslint 8.77.0</b>: 127 rules (63 of them use types)</summary>

`@typescript-eslint/adjacent-overload-signatures`, `@typescript-eslint/array-type`, `@typescript-eslint/await-thenable`, `@typescript-eslint/ban-ts-comment`, `@typescript-eslint/ban-tslint-comment`, `@typescript-eslint/class-literal-property-style`, `@typescript-eslint/class-methods-use-this`, `@typescript-eslint/consistent-generic-constructors`, `@typescript-eslint/consistent-indexed-object-style`, `@typescript-eslint/consistent-return`, `@typescript-eslint/consistent-type-assertions`, `@typescript-eslint/consistent-type-definitions`, `@typescript-eslint/consistent-type-exports`, `@typescript-eslint/consistent-type-imports`, `@typescript-eslint/default-param-last`, `@typescript-eslint/dot-notation`, `@typescript-eslint/explicit-function-return-type`, `@typescript-eslint/explicit-member-accessibility`, `@typescript-eslint/explicit-module-boundary-types`, `@typescript-eslint/init-declarations`, `@typescript-eslint/max-params`, `@typescript-eslint/member-ordering`, `@typescript-eslint/method-signature-style`, `@typescript-eslint/naming-convention`, `@typescript-eslint/no-array-constructor`, `@typescript-eslint/no-array-delete`, `@typescript-eslint/no-base-to-string`, `@typescript-eslint/no-confusing-non-null-assertion`, `@typescript-eslint/no-confusing-void-expression`, `@typescript-eslint/no-deprecated`, `@typescript-eslint/no-dupe-class-members`, `@typescript-eslint/no-duplicate-enum-values`, `@typescript-eslint/no-duplicate-type-constituents`, `@typescript-eslint/no-dynamic-delete`, `@typescript-eslint/no-empty-function`, `@typescript-eslint/no-empty-object-type`, `@typescript-eslint/no-explicit-any`, `@typescript-eslint/no-extra-non-null-assertion`, `@typescript-eslint/no-extraneous-class`, `@typescript-eslint/no-floating-promises`, `@typescript-eslint/no-for-in-array`, `@typescript-eslint/no-generated-empty-object-type`, `@typescript-eslint/no-implied-eval`, `@typescript-eslint/no-import-type-side-effects`, `@typescript-eslint/no-inferrable-types`, `@typescript-eslint/no-invalid-this`, `@typescript-eslint/no-invalid-void-type`, `@typescript-eslint/no-magic-numbers`, `@typescript-eslint/no-meaningless-void-operator`, `@typescript-eslint/no-misused-new`, `@typescript-eslint/no-misused-promises`, `@typescript-eslint/no-misused-spread`, `@typescript-eslint/no-mixed-enums`, `@typescript-eslint/no-namespace`, `@typescript-eslint/no-non-null-asserted-nullish-coalescing`, `@typescript-eslint/no-non-null-asserted-optional-chain`, `@typescript-eslint/no-non-null-assertion`, `@typescript-eslint/no-redeclare`, `@typescript-eslint/no-redundant-type-constituents`, `@typescript-eslint/no-require-imports`, `@typescript-eslint/no-restricted-types`, `@typescript-eslint/no-shadow`, `@typescript-eslint/no-this-alias`, `@typescript-eslint/no-unnecessary-boolean-literal-compare`, `@typescript-eslint/no-unnecessary-condition`, `@typescript-eslint/no-unnecessary-parameter-property-assignment`, `@typescript-eslint/no-unnecessary-qualifier`, `@typescript-eslint/no-unnecessary-template-expression`, `@typescript-eslint/no-unnecessary-type-arguments`, `@typescript-eslint/no-unnecessary-type-assertion`, `@typescript-eslint/no-unnecessary-type-constraint`, `@typescript-eslint/no-unnecessary-type-conversion`, `@typescript-eslint/no-unnecessary-type-parameters`, `@typescript-eslint/no-unsafe-argument`, `@typescript-eslint/no-unsafe-assignment`, `@typescript-eslint/no-unsafe-call`, `@typescript-eslint/no-unsafe-declaration-merging`, `@typescript-eslint/no-unsafe-enum-assignment`, `@typescript-eslint/no-unsafe-enum-comparison`, `@typescript-eslint/no-unsafe-function-type`, `@typescript-eslint/no-unsafe-member-access`, `@typescript-eslint/no-unsafe-return`, `@typescript-eslint/no-unsafe-type-assertion`, `@typescript-eslint/no-unsafe-unary-minus`, `@typescript-eslint/no-unused-expressions`, `@typescript-eslint/no-unused-private-class-members`, `@typescript-eslint/no-unused-vars`, `@typescript-eslint/no-use-before-define`, `@typescript-eslint/no-useless-constructor`, `@typescript-eslint/no-useless-default-assignment`, `@typescript-eslint/no-useless-empty-export`, `@typescript-eslint/no-wrapper-object-types`, `@typescript-eslint/non-nullable-type-assertion-style`, `@typescript-eslint/only-throw-error`, `@typescript-eslint/parameter-properties`, `@typescript-eslint/prefer-as-const`, `@typescript-eslint/prefer-destructuring`, `@typescript-eslint/prefer-enum-initializers`, `@typescript-eslint/prefer-find`, `@typescript-eslint/prefer-for-of`, `@typescript-eslint/prefer-function-type`, `@typescript-eslint/prefer-includes`, `@typescript-eslint/prefer-literal-enum-member`, `@typescript-eslint/prefer-namespace-keyword`, `@typescript-eslint/prefer-nullish-coalescing`, `@typescript-eslint/prefer-optional-chain`, `@typescript-eslint/prefer-promise-reject-errors`, `@typescript-eslint/prefer-readonly`, `@typescript-eslint/prefer-readonly-parameter-types`, `@typescript-eslint/prefer-reduce-type-parameter`, `@typescript-eslint/prefer-regexp-exec`, `@typescript-eslint/prefer-return-this-type`, `@typescript-eslint/prefer-string-starts-ends-with`, `@typescript-eslint/promise-function-async`, `@typescript-eslint/related-getter-setter-pairs`, `@typescript-eslint/require-array-sort-compare`, `@typescript-eslint/require-await`, `@typescript-eslint/restrict-plus-operands`, `@typescript-eslint/restrict-template-expressions`, `@typescript-eslint/return-await`, `@typescript-eslint/strict-boolean-expressions`, `@typescript-eslint/strict-void-return`, `@typescript-eslint/switch-exhaustiveness-check`, `@typescript-eslint/triple-slash-reference`, `@typescript-eslint/unbound-method`, `@typescript-eslint/unified-signatures`, `@typescript-eslint/use-unknown-in-catch-callback-variable`

</details>

<details>
<summary><b>eslint-plugin-unicorn 81.0.2</b>: 105 rules</summary>

`unicorn/better-regex`, `unicorn/consistent-assert`, `unicorn/consistent-date-clone`, `unicorn/consistent-empty-array-spread`, `unicorn/consistent-existence-index-check`, `unicorn/consistent-function-scoping`, `unicorn/consistent-template-literal-escape`, `unicorn/custom-error-definition`, `unicorn/error-message`, `unicorn/escape-case`, `unicorn/explicit-length-check`, `unicorn/isolated-functions`, `unicorn/new-for-builtins`, `unicorn/no-accessor-recursion`, `unicorn/no-anonymous-default-export`, `unicorn/no-array-callback-reference`, `unicorn/no-array-method-this-argument`, `unicorn/no-array-reverse`, `unicorn/no-array-sort`, `unicorn/no-await-expression-member`, `unicorn/no-await-in-promise-methods`, `unicorn/no-console-spaces`, `unicorn/no-for-each`, `unicorn/no-hex-escape`, `unicorn/no-immediate-mutation`, `unicorn/no-instanceof-builtins`, `unicorn/no-invalid-fetch-options`, `unicorn/no-keyword-prefix`, `unicorn/no-lonely-if`, `unicorn/no-named-default`, `unicorn/no-negated-condition`, `unicorn/no-negation-in-equality-check`, `unicorn/no-nested-ternary`, `unicorn/no-new-array`, `unicorn/no-new-buffer`, `unicorn/no-process-exit`, `unicorn/no-single-promise-in-promise-methods`, `unicorn/no-static-only-class`, `unicorn/no-thenable`, `unicorn/no-this-assignment`, `unicorn/no-typeof-undefined`, `unicorn/no-unnecessary-array-flat-depth`, `unicorn/no-unnecessary-array-splice-count`, `unicorn/no-unnecessary-await`, `unicorn/no-unnecessary-slice-end`, `unicorn/no-unreadable-array-destructuring`, `unicorn/no-unreadable-iife`, `unicorn/no-unused-properties`, `unicorn/no-useless-collection-argument`, `unicorn/no-useless-error-capture-stack-trace`, `unicorn/no-useless-fallback-in-spread`, `unicorn/no-useless-iterator-to-array`, `unicorn/no-useless-length-check`, `unicorn/no-useless-promise-resolve-reject`, `unicorn/no-useless-spread`, `unicorn/no-useless-switch-case`, `unicorn/no-useless-undefined`, `unicorn/no-zero-fractions`, `unicorn/prefer-array-flat`, `unicorn/prefer-array-flat-map`, `unicorn/prefer-array-index-of`, `unicorn/prefer-array-some`, `unicorn/prefer-bigint-literals`, `unicorn/prefer-blob-reading-methods`, `unicorn/prefer-class-fields`, `unicorn/prefer-code-point`, `unicorn/prefer-date-now`, `unicorn/prefer-default-parameters`, `unicorn/prefer-export-from`, `unicorn/prefer-import-meta-properties`, `unicorn/prefer-json-parse-buffer`, `unicorn/prefer-logical-operator-over-ternary`, `unicorn/prefer-math-min-max`, `unicorn/prefer-math-trunc`, `unicorn/prefer-modern-math-apis`, `unicorn/prefer-module`, `unicorn/prefer-native-coercion-functions`, `unicorn/prefer-negative-index`, `unicorn/prefer-node-protocol`, `unicorn/prefer-number-properties`, `unicorn/prefer-object-from-entries`, `unicorn/prefer-prototype-methods`, `unicorn/prefer-reflect-apply`, `unicorn/prefer-response-static-json`, `unicorn/prefer-set-size`, `unicorn/prefer-simple-condition-first`, `unicorn/prefer-single-call`, `unicorn/prefer-spread`, `unicorn/prefer-string-raw`, `unicorn/prefer-string-replace-all`, `unicorn/prefer-string-slice`, `unicorn/prefer-string-trim-start-end`, `unicorn/prefer-structured-clone`, `unicorn/prefer-switch`, `unicorn/prefer-ternary`, `unicorn/prefer-type-error`, `unicorn/relative-url-style`, `unicorn/require-array-join-separator`, `unicorn/require-module-attributes`, `unicorn/require-module-specifiers`, `unicorn/require-number-to-fixed-digits-argument`, `unicorn/switch-case-braces`, `unicorn/switch-case-break-position`, `unicorn/text-encoding-identifier-case`, `unicorn/throw-new-error`

The browsers, Electron and Node.js versions of `unicorn/no-unnecessary-polyfills` are those of browserslist 4.30.0; the data of the browsers is that of [caniuse.com](https://caniuse.com) (caniuse-lite, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)).

</details>

<details>
<summary><b>@stylistic/eslint-plugin 6.1.1</b>: 55 rules</summary>

`@stylistic/array-bracket-spacing`, `@stylistic/arrow-parens`, `@stylistic/arrow-spacing`, `@stylistic/block-spacing`, `@stylistic/brace-style`, `@stylistic/comma-dangle`, `@stylistic/comma-spacing`, `@stylistic/comma-style`, `@stylistic/computed-property-spacing`, `@stylistic/dot-location`, `@stylistic/eol-last`, `@stylistic/exp-jsx-props-style`, `@stylistic/function-call-argument-newline`, `@stylistic/function-call-spacing`, `@stylistic/function-paren-newline`, `@stylistic/implicit-arrow-linebreak`, `@stylistic/indent`, `@stylistic/key-spacing`, `@stylistic/keyword-spacing`, `@stylistic/lines-between-class-members`, `@stylistic/list-style`, `@stylistic/member-delimiter-style`, `@stylistic/multiline-ternary`, `@stylistic/new-parens`, `@stylistic/no-extra-parens`, `@stylistic/no-extra-semi`, `@stylistic/no-floating-decimal`, `@stylistic/no-mixed-spaces-and-tabs`, `@stylistic/no-multi-spaces`, `@stylistic/no-trailing-spaces`, `@stylistic/no-whitespace-before-property`, `@stylistic/nonblock-statement-body-position`, `@stylistic/object-curly-newline`, `@stylistic/object-curly-spacing`, `@stylistic/object-property-newline`, `@stylistic/one-var-declaration-per-line`, `@stylistic/quote-props`, `@stylistic/quotes`, `@stylistic/rest-spread-spacing`, `@stylistic/semi`, `@stylistic/semi-spacing`, `@stylistic/semi-style`, `@stylistic/space-before-blocks`, `@stylistic/space-before-function-paren`, `@stylistic/space-in-parens`, `@stylistic/space-infix-ops`, `@stylistic/space-unary-ops`, `@stylistic/spaced-comment`, `@stylistic/switch-colon-spacing`, `@stylistic/template-curly-spacing`, `@stylistic/template-tag-spacing`, `@stylistic/type-annotation-spacing`, `@stylistic/type-generic-spacing`, `@stylistic/type-named-tuple-spacing`, `@stylistic/yield-star-spacing`

</details>

<details>
<summary><b>eslint-plugin-perfectionist 5.14.0</b>: 14 rules</summary>

`perfectionist/sort-array-includes`, `perfectionist/sort-classes`, `perfectionist/sort-export-attributes`, `perfectionist/sort-exports`, `perfectionist/sort-heritage-clauses`, `perfectionist/sort-import-attributes`, `perfectionist/sort-imports`, `perfectionist/sort-intersection-types`, `perfectionist/sort-maps`, `perfectionist/sort-named-exports`, `perfectionist/sort-named-imports`, `perfectionist/sort-sets`, `perfectionist/sort-switch-case`, `perfectionist/sort-union-types`

</details>

<details>
<summary><b>@eslint-community/eslint-plugin-eslint-comments 4.8.1</b>: 8 rules</summary>

`@eslint-community/eslint-comments/disable-enable-pair`, `@eslint-community/eslint-comments/no-aggregating-enable`, `@eslint-community/eslint-comments/no-duplicate-disable`, `@eslint-community/eslint-comments/no-restricted-disable`, `@eslint-community/eslint-comments/no-unlimited-disable`, `@eslint-community/eslint-comments/no-unused-enable`, `@eslint-community/eslint-comments/no-use`, `@eslint-community/eslint-comments/require-description` (`no-unused-disable`, deprecated since 4.7.0, is not ported: ESLint's own reports of unused directives replace it)

</details>

<details>
<summary><b>eslint-plugin-promise 7.3.0</b>: 17 rules</summary>

`promise/always-return`, `promise/avoid-new`, `promise/catch-or-return`, `promise/no-callback-in-promise`, `promise/no-multiple-resolved`, `promise/no-native`, `promise/no-nesting`, `promise/no-new-statics`, `promise/no-promise-in-callback`, `promise/no-return-in-finally`, `promise/no-return-wrap`, `promise/param-names`, `promise/prefer-await-to-callbacks`, `promise/prefer-await-to-then`, `promise/prefer-catch`, `promise/spec-only`, `promise/valid-params`

</details>

<details>
<summary><b>eslint-plugin-regexp 3.3.3</b>: 82 rules (11 of them use types)</summary>

`regexp/confusing-quantifier`, `regexp/control-character-escape`, `regexp/grapheme-string-literal`, `regexp/hexadecimal-escape`, `regexp/letter-case`, `regexp/match-any`, `regexp/negation`, `regexp/no-contradiction-with-assertion`, `regexp/no-control-character`, `regexp/no-dupe-characters-character-class`, `regexp/no-dupe-disjunctions`, `regexp/no-empty-alternative`, `regexp/no-empty-capturing-group`, `regexp/no-empty-character-class`, `regexp/no-empty-group`, `regexp/no-empty-lookarounds-assertion`, `regexp/no-empty-string-literal`, `regexp/no-escape-backspace`, `regexp/no-extra-lookaround-assertions`, `regexp/no-invalid-regexp`, `regexp/no-invisible-character`, `regexp/no-lazy-ends`, `regexp/no-legacy-features`, `regexp/no-misleading-capturing-group`, `regexp/no-misleading-unicode-character`, `regexp/no-missing-g-flag`, `regexp/no-non-standard-flag`, `regexp/no-obscure-range`, `regexp/no-octal`, `regexp/no-optional-assertion`, `regexp/no-potentially-useless-backreference`, `regexp/no-standalone-backslash`, `regexp/no-super-linear-backtracking`, `regexp/no-super-linear-move`, `regexp/no-trivially-nested-assertion`, `regexp/no-trivially-nested-quantifier`, `regexp/no-unused-capturing-group`, `regexp/no-useless-assertions`, `regexp/no-useless-backreference`, `regexp/no-useless-character-class`, `regexp/no-useless-dollar-replacements`, `regexp/no-useless-escape`, `regexp/no-useless-flag`, `regexp/no-useless-lazy`, `regexp/no-useless-non-capturing-group`, `regexp/no-useless-quantifier`, `regexp/no-useless-range`, `regexp/no-useless-set-operand`, `regexp/no-useless-string-literal`, `regexp/no-useless-two-nums-quantifier`, `regexp/no-zero-quantifier`, `regexp/optimal-lookaround-quantifier`, `regexp/optimal-quantifier-concatenation`, `regexp/prefer-character-class`, `regexp/prefer-d`, `regexp/prefer-escape-replacement-dollar-char`, `regexp/prefer-lookaround`, `regexp/prefer-named-backreference`, `regexp/prefer-named-capture-group`, `regexp/prefer-named-replacement`, `regexp/prefer-plus-quantifier`, `regexp/prefer-predefined-assertion`, `regexp/prefer-quantifier`, `regexp/prefer-question-quantifier`, `regexp/prefer-range`, `regexp/prefer-regexp-exec`, `regexp/prefer-regexp-test`, `regexp/prefer-result-array-groups`, `regexp/prefer-set-operation`, `regexp/prefer-star-quantifier`, `regexp/prefer-unicode-codepoint-escapes`, `regexp/prefer-w`, `regexp/require-unicode-regexp`, `regexp/require-unicode-sets-regexp`, `regexp/simplify-set-operations`, `regexp/sort-alternatives`, `regexp/sort-character-class-elements`, `regexp/sort-flags`, `regexp/strict`, `regexp/unicode-escape`, `regexp/unicode-property`, `regexp/use-ignore-case`

</details>

<details>
<summary><b>eslint-plugin-import-x 4.20.4</b>: 52 rules</summary>

`import-x/avoid-barrel-files`, `import-x/avoid-importing-barrel-files`, `import-x/avoid-namespace-import`, `import-x/avoid-re-export-all`, `import-x/consistent-type-specifier-style`, `import-x/default`, `import-x/dynamic-import-chunkname`, `import-x/export`, `import-x/exports-last`, `import-x/extensions`, `import-x/first`, `import-x/group-exports`, `import-x/imports-first`, `import-x/max-dependencies`, `import-x/named`, `import-x/namespace`, `import-x/newline-after-import`, `import-x/no-absolute-path`, `import-x/no-amd`, `import-x/no-anonymous-default-export`, `import-x/no-commonjs`, `import-x/no-cycle`, `import-x/no-default-export`, `import-x/no-deprecated`, `import-x/no-duplicates`, `import-x/no-dynamic-require`, `import-x/no-empty-named-blocks`, `import-x/no-extraneous-dependencies`, `import-x/no-import-module-exports`, `import-x/no-internal-modules`, `import-x/no-mutable-exports`, `import-x/no-named-as-default`, `import-x/no-named-as-default-member`, `import-x/no-named-default`, `import-x/no-named-export`, `import-x/no-namespace`, `import-x/no-nodejs-modules`, `import-x/no-relative-packages`, `import-x/no-relative-parent-imports`, `import-x/no-rename-default`, `import-x/no-restricted-paths`, `import-x/no-self-import`, `import-x/no-self-package-import`, `import-x/no-unassigned-import`, `import-x/no-unresolved`, `import-x/no-unused-modules`, `import-x/no-useless-path-segments`, `import-x/no-webpack-loader-syntax`, `import-x/order`, `import-x/prefer-default-export`, `import-x/prefer-namespace-import`, `import-x/unambiguous`

The ones that find the file of a module do it with veslint's own port of the resolvers of the plugin's settings: the one it has (`createNodeResolver`), `eslint-import-resolver-typescript` and `eslint-import-resolver-node`, with their options, and `import-x/extensions`, `import-x/ignore`, `import-x/core-modules`, `import-x/internal-regex`, `import-x/external-module-folders` and `import-x/parsers`. With any other resolver, which is JavaScript, those rules report nothing and veslint says so in a warning that names it.

The ones that look into the modules a file imports (`import-x/export`, `import-x/named`, `import-x/namespace`, `import-x/no-cycle`, `import-x/no-unused-modules`…) parse each module once per run, for all the files that import it, JavaScript ones too.

</details>

<details>
<summary><b>eslint-plugin-react-hooks 7.1.1</b>: 29 rules</summary>

`react-hooks/capitalized-calls`, `react-hooks/component-hook-factories`, `react-hooks/config`, `react-hooks/error-boundaries`, `react-hooks/exhaustive-deps`, `react-hooks/exhaustive-effect-dependencies`, `react-hooks/fbt`, `react-hooks/gating`, `react-hooks/globals`, `react-hooks/hooks`, `react-hooks/immutability`, `react-hooks/incompatible-library`, `react-hooks/invariant`, `react-hooks/memo-dependencies`, `react-hooks/memoized-effect-dependencies`, `react-hooks/no-deriving-state-in-effects`, `react-hooks/preserve-manual-memoization`, `react-hooks/purity`, `react-hooks/refs`, `react-hooks/rule-suppression`, `react-hooks/rules-of-hooks`, `react-hooks/set-state-in-effect`, `react-hooks/set-state-in-render`, `react-hooks/static-components`, `react-hooks/syntax`, `react-hooks/todo`, `react-hooks/unsupported-syntax`, `react-hooks/use-memo`, `react-hooks/void-use-memo`

`react-hooks/exhaustive-deps` and `react-hooks/rules-of-hooks` are rules of their own, and `react-hooks/component-hook-factories` has reported nothing since 7.1. The other 26 report what the React Compiler finds: its analysis is ported to V and runs once per file. As with the plugin, these find nothing in `.vue` and `.svelte` files.

</details>

<details>
<summary><b>eslint-plugin-react 7.37.5</b>: 103 rules</summary>

`react/boolean-prop-naming`, `react/button-has-type`, `react/checked-requires-onchange-or-readonly`, `react/default-props-match-prop-types`, `react/destructuring-assignment`, `react/display-name`, `react/forbid-component-props`, `react/forbid-dom-props`, `react/forbid-elements`, `react/forbid-foreign-prop-types`, `react/forbid-prop-types`, `react/forward-ref-uses-ref`, `react/function-component-definition`, `react/hook-use-state`, `react/iframe-missing-sandbox`, `react/jsx-boolean-value`, `react/jsx-child-element-spacing`, `react/jsx-closing-bracket-location`, `react/jsx-closing-tag-location`, `react/jsx-curly-brace-presence`, `react/jsx-curly-newline`, `react/jsx-curly-spacing`, `react/jsx-equals-spacing`, `react/jsx-filename-extension`, `react/jsx-first-prop-new-line`, `react/jsx-fragments`, `react/jsx-handler-names`, `react/jsx-indent`, `react/jsx-indent-props`, `react/jsx-key`, `react/jsx-max-depth`, `react/jsx-max-props-per-line`, `react/jsx-newline`, `react/jsx-no-bind`, `react/jsx-no-comment-textnodes`, `react/jsx-no-constructed-context-values`, `react/jsx-no-duplicate-props`, `react/jsx-no-leaked-render`, `react/jsx-no-literals`, `react/jsx-no-script-url`, `react/jsx-no-target-blank`, `react/jsx-no-undef`, `react/jsx-no-useless-fragment`, `react/jsx-one-expression-per-line`, `react/jsx-pascal-case`, `react/jsx-props-no-multi-spaces`, `react/jsx-props-no-spread-multi`, `react/jsx-props-no-spreading`, `react/jsx-sort-default-props`, `react/jsx-sort-props`, `react/jsx-space-before-closing`, `react/jsx-tag-spacing`, `react/jsx-uses-react`, `react/jsx-uses-vars`, `react/jsx-wrap-multilines`, `react/no-access-state-in-setstate`, `react/no-adjacent-inline-elements`, `react/no-array-index-key`, `react/no-arrow-function-lifecycle`, `react/no-children-prop`, `react/no-danger`, `react/no-danger-with-children`, `react/no-deprecated`, `react/no-did-mount-set-state`, `react/no-did-update-set-state`, `react/no-direct-mutation-state`, `react/no-find-dom-node`, `react/no-invalid-html-attribute`, `react/no-is-mounted`, `react/no-multi-comp`, `react/no-namespace`, `react/no-object-type-as-default-prop`, `react/no-redundant-should-component-update`, `react/no-render-return-value`, `react/no-set-state`, `react/no-string-refs`, `react/no-this-in-sfc`, `react/no-typos`, `react/no-unescaped-entities`, `react/no-unknown-property`, `react/no-unsafe`, `react/no-unstable-nested-components`, `react/no-unused-class-component-methods`, `react/no-unused-prop-types`, `react/no-unused-state`, `react/no-will-update-set-state`, `react/prefer-es6-class`, `react/prefer-exact-props`, `react/prefer-read-only-props`, `react/prefer-stateless-function`, `react/prop-types`, `react/react-in-jsx-scope`, `react/require-default-props`, `react/require-optimization`, `react/require-render-return`, `react/self-closing-comp`, `react/sort-comp`, `react/sort-default-props`, `react/sort-prop-types`, `react/state-in-constructor`, `react/static-property-placement`, `react/style-prop-object`, `react/void-dom-elements-no-children`

</details>

<details>
<summary><b>eslint-plugin-jsx-a11y 6.10.2</b>: 39 rules</summary>

`jsx-a11y/accessible-emoji`, `jsx-a11y/alt-text`, `jsx-a11y/anchor-ambiguous-text`, `jsx-a11y/anchor-has-content`, `jsx-a11y/anchor-is-valid`, `jsx-a11y/aria-activedescendant-has-tabindex`, `jsx-a11y/aria-props`, `jsx-a11y/aria-proptypes`, `jsx-a11y/aria-role`, `jsx-a11y/aria-unsupported-elements`, `jsx-a11y/autocomplete-valid`, `jsx-a11y/click-events-have-key-events`, `jsx-a11y/control-has-associated-label`, `jsx-a11y/heading-has-content`, `jsx-a11y/html-has-lang`, `jsx-a11y/iframe-has-title`, `jsx-a11y/img-redundant-alt`, `jsx-a11y/interactive-supports-focus`, `jsx-a11y/label-has-associated-control`, `jsx-a11y/label-has-for`, `jsx-a11y/lang`, `jsx-a11y/media-has-caption`, `jsx-a11y/mouse-events-have-key-events`, `jsx-a11y/no-access-key`, `jsx-a11y/no-aria-hidden-on-focusable`, `jsx-a11y/no-autofocus`, `jsx-a11y/no-distracting-elements`, `jsx-a11y/no-interactive-element-to-noninteractive-role`, `jsx-a11y/no-noninteractive-element-interactions`, `jsx-a11y/no-noninteractive-element-to-interactive-role`, `jsx-a11y/no-noninteractive-tabindex`, `jsx-a11y/no-onchange`, `jsx-a11y/no-redundant-roles`, `jsx-a11y/no-static-element-interactions`, `jsx-a11y/prefer-tag-over-role`, `jsx-a11y/role-has-required-aria-props`, `jsx-a11y/role-supports-aria-props`, `jsx-a11y/scope`, `jsx-a11y/tabindex-no-positive`

</details>

<details>
<summary><b>eslint-plugin-vue 10.14.0</b> (the templates and scripts of <code>.vue</code> files, and the components of TypeScript files): 256 rules</summary>

`vue/array-bracket-newline`, `vue/array-bracket-spacing`, `vue/array-element-newline`, `vue/arrow-spacing`, `vue/attribute-hyphenation`, `vue/attributes-order`, `vue/block-lang`, `vue/block-order`, `vue/block-spacing`, `vue/block-tag-newline`, `vue/brace-style`, `vue/camelcase`, `vue/comma-dangle`, `vue/comma-spacing`, `vue/comma-style`, `vue/comment-directive`, `vue/component-api-style`, `vue/component-definition-name-casing`, `vue/component-name-in-template-casing`, `vue/component-options-name-casing`, `vue/custom-event-name-casing`, `vue/define-emits-declaration`, `vue/define-macros-order`, `vue/define-props-declaration`, `vue/define-props-destructuring`, `vue/dot-location`, `vue/dot-notation`, `vue/enforce-style-attribute`, `vue/eqeqeq`, `vue/first-attribute-linebreak`, `vue/func-call-spacing`, `vue/html-button-has-type`, `vue/html-closing-bracket-newline`, `vue/html-closing-bracket-spacing`, `vue/html-comment-content-newline`, `vue/html-comment-content-spacing`, `vue/html-comment-indent`, `vue/html-end-tags`, `vue/html-indent`, `vue/html-quotes`, `vue/html-self-closing`, `vue/jsx-uses-vars`, `vue/key-spacing`, `vue/keyword-spacing`, `vue/match-component-file-name`, `vue/match-component-import-name`, `vue/max-attributes-per-line`, `vue/max-len`, `vue/max-lines-per-block`, `vue/max-props`, `vue/max-template-depth`, `vue/multi-word-component-names`, `vue/multiline-html-element-content-newline`, `vue/multiline-ternary`, `vue/mustache-interpolation-spacing`, `vue/new-line-between-multi-line-property`, `vue/next-tick-style`, `vue/no-arrow-functions-in-watch`, `vue/no-async-in-computed-properties`, `vue/no-bare-strings-in-template`, `vue/no-boolean-default`, `vue/no-child-content`, `vue/no-computed-properties-in-data`, `vue/no-console`, `vue/no-constant-condition`, `vue/no-content-outside-block`, `vue/no-custom-modifiers-on-v-model`, `vue/no-define-model-default`, `vue/no-deprecated-data-object-declaration`, `vue/no-deprecated-delete-set`, `vue/no-deprecated-destroyed-lifecycle`, `vue/no-deprecated-dollar-listeners-api`, `vue/no-deprecated-dollar-scopedslots-api`, `vue/no-deprecated-events-api`, `vue/no-deprecated-filter`, `vue/no-deprecated-functional-template`, `vue/no-deprecated-html-element-is`, `vue/no-deprecated-inline-template`, `vue/no-deprecated-model-definition`, `vue/no-deprecated-props-default-this`, `vue/no-deprecated-router-link-tag-prop`, `vue/no-deprecated-scope-attribute`, `vue/no-deprecated-slot-attribute`, `vue/no-deprecated-slot-scope-attribute`, `vue/no-deprecated-v-bind-sync`, `vue/no-deprecated-v-is`, `vue/no-deprecated-v-on-native-modifier`, `vue/no-deprecated-v-on-number-modifiers`, `vue/no-deprecated-vue-config-keycodes`, `vue/no-dupe-keys`, `vue/no-dupe-v-else-if`, `vue/no-duplicate-attr-inheritance`, `vue/no-duplicate-attributes`, `vue/no-duplicate-class-names`, `vue/no-empty-component-block`, `vue/no-empty-pattern`, `vue/no-export-in-script-setup`, `vue/no-expose-after-await`, `vue/no-extra-parens`, `vue/no-implicit-coercion`, `vue/no-import-compiler-macros`, `vue/no-irregular-whitespace`, `vue/no-lifecycle-after-await`, `vue/no-literals-in-template`, `vue/no-lone-template`, `vue/no-loss-of-precision`, `vue/no-multi-spaces`, `vue/no-multiple-objects-in-class`, `vue/no-multiple-slot-args`, `vue/no-multiple-template-root`, `vue/no-mutating-props`, `vue/no-negated-condition`, `vue/no-negated-v-if-condition`, `vue/no-parsing-error`, `vue/no-potential-component-option-typo`, `vue/no-props-shadow`, `vue/no-ref-as-operand`, `vue/no-ref-object-reactivity-loss`, `vue/no-required-prop-with-default`, `vue/no-reserved-component-names`, `vue/no-reserved-keys`, `vue/no-reserved-props`, `vue/no-restricted-block`, `vue/no-restricted-call-after-await`, `vue/no-restricted-class`, `vue/no-restricted-component-names`, `vue/no-restricted-component-options`, `vue/no-restricted-custom-event`, `vue/no-restricted-html-elements`, `vue/no-restricted-props`, `vue/no-restricted-static-attribute`, `vue/no-restricted-syntax`, `vue/no-restricted-v-bind`, `vue/no-restricted-v-on`, `vue/no-root-v-if`, `vue/no-setup-props-reactivity-loss`, `vue/no-shadow-native-events`, `vue/no-shared-component-data`, `vue/no-side-effects-in-computed-properties`, `vue/no-spaces-around-equal-signs-in-attribute`, `vue/no-sparse-arrays`, `vue/no-static-inline-styles`, `vue/no-template-key`, `vue/no-template-shadow`, `vue/no-template-target-blank`, `vue/no-textarea-mustache`, `vue/no-this-in-before-route-enter`, `vue/no-undef-components`, `vue/no-undef-directives`, `vue/no-undef-properties`, `vue/no-unsupported-features`, `vue/no-unused-components`, `vue/no-unused-emit-declarations`, `vue/no-unused-properties`, `vue/no-unused-refs`, `vue/no-unused-vars`, `vue/no-use-computed-property-like-method`, `vue/no-use-v-else-with-v-for`, `vue/no-use-v-if-with-v-for`, `vue/no-useless-concat`, `vue/no-useless-mustaches`, `vue/no-useless-template-attributes`, `vue/no-useless-v-bind`, `vue/no-v-for-template-key`, `vue/no-v-for-template-key-on-child`, `vue/no-v-html`, `vue/no-v-model-argument`, `vue/no-v-text`, `vue/no-v-text-v-html-on-component`, `vue/no-watch-after-await`, `vue/object-curly-newline`, `vue/object-curly-spacing`, `vue/object-property-newline`, `vue/object-shorthand`, `vue/one-component-per-file`, `vue/operator-linebreak`, `vue/order-in-components`, `vue/padding-line-between-blocks`, `vue/padding-line-between-tags`, `vue/padding-lines-in-component-definition`, `vue/prefer-define-options`, `vue/prefer-import-from-vue`, `vue/prefer-prop-type-boolean-first`, `vue/prefer-separate-static-class`, `vue/prefer-single-event-payload`, `vue/prefer-template`, `vue/prefer-true-attribute-shorthand`, `vue/prefer-use-template-ref`, `vue/prefer-v-model`, `vue/prop-name-casing`, `vue/quote-props`, `vue/require-component-is`, `vue/require-default-export`, `vue/require-default-prop`, `vue/require-direct-export`, `vue/require-emit-validator`, `vue/require-explicit-emits`, `vue/require-explicit-slots`, `vue/require-expose`, `vue/require-macro-variable-name`, `vue/require-name-property`, `vue/require-prop-comment`, `vue/require-prop-type-constructor`, `vue/require-prop-types`, `vue/require-render-return`, `vue/require-slots-as-functions`, `vue/require-toggle-inside-transition`, `vue/require-typed-object-prop`, `vue/require-typed-ref`, `vue/require-v-for-key`, `vue/require-valid-default-prop`, `vue/restricted-component-names`, `vue/return-in-computed-property`, `vue/return-in-emits-validator`, `vue/script-indent`, `vue/singleline-html-element-content-newline`, `vue/slot-name-casing`, `vue/sort-keys`, `vue/space-in-parens`, `vue/space-infix-ops`, `vue/space-unary-ops`, `vue/static-class-names-order`, `vue/template-curly-spacing`, `vue/this-in-template`, `vue/use-v-on-exact`, `vue/v-bind-style`, `vue/v-for-delimiter-style`, `vue/v-if-else-key`, `vue/v-on-event-hyphenation`, `vue/v-on-handler-style`, `vue/v-on-style`, `vue/v-slot-style`, `vue/valid-attribute-name`, `vue/valid-define-emits`, `vue/valid-define-options`, `vue/valid-define-props`, `vue/valid-model-definition`, `vue/valid-next-tick`, `vue/valid-template-root`, `vue/valid-v-bind`, `vue/valid-v-bind-sync`, `vue/valid-v-cloak`, `vue/valid-v-else`, `vue/valid-v-else-if`, `vue/valid-v-for`, `vue/valid-v-html`, `vue/valid-v-if`, `vue/valid-v-is`, `vue/valid-v-memo`, `vue/valid-v-model`, `vue/valid-v-on`, `vue/valid-v-once`, `vue/valid-v-pre`, `vue/valid-v-show`, `vue/valid-v-slot`, `vue/valid-v-text`

Its 38 wrappers of rules of ESLint core and ESLint Stylistic, which run veslint's port of the wrapped rule on the expressions of the template (ESLint Stylistic's when `@stylistic/eslint-plugin` resolves from the current directory, as eslint-plugin-vue chooses, ESLint core's otherwise): `vue/array-bracket-newline`, `vue/array-bracket-spacing`, `vue/array-element-newline`, `vue/arrow-spacing`, `vue/block-spacing`, `vue/brace-style`, `vue/camelcase`, `vue/comma-dangle`, `vue/comma-spacing`, `vue/comma-style`, `vue/dot-location`, `vue/dot-notation`, `vue/eqeqeq`, `vue/func-call-spacing`, `vue/key-spacing`, `vue/keyword-spacing`, `vue/multiline-ternary`, `vue/no-console`, `vue/no-constant-condition`, `vue/no-empty-pattern`, `vue/no-extra-parens`, `vue/no-implicit-coercion`, `vue/no-loss-of-precision`, `vue/no-negated-condition`, `vue/no-restricted-syntax`, `vue/no-sparse-arrays`, `vue/no-useless-concat`, `vue/object-curly-newline`, `vue/object-curly-spacing`, `vue/object-property-newline`, `vue/object-shorthand`, `vue/operator-linebreak`, `vue/prefer-template`, `vue/quote-props`, `vue/space-in-parens`, `vue/space-infix-ops`, `vue/space-unary-ops`, `vue/template-curly-spacing`.

</details>

<details>
<summary><b>eslint-plugin-svelte 3.24.1</b> (the templates and scripts of <code>.svelte</code> files, and the <code>.svelte.ts</code> modules and TypeScript files its rules also lint): 86 rules</summary>

`svelte/@typescript-eslint/no-unnecessary-condition`, `svelte/block-lang`, `svelte/button-has-type`, `svelte/comment-directive`, `svelte/consistent-selector-style`, `svelte/derived-has-same-inputs-outputs`, `svelte/experimental-require-slot-types`, `svelte/experimental-require-strict-events`, `svelte/first-attribute-linebreak`, `svelte/html-closing-bracket-new-line`, `svelte/html-closing-bracket-spacing`, `svelte/html-quotes`, `svelte/html-self-closing`, `svelte/indent`, `svelte/infinite-reactive-loop`, `svelte/max-attributes-per-line`, `svelte/max-lines-per-block`, `svelte/mustache-spacing`, `svelte/no-add-event-listener`, `svelte/no-at-const-tags`, `svelte/no-at-debug-tags`, `svelte/no-at-html-tags`, `svelte/no-bind-value-on-checkable-inputs`, `svelte/no-conflicting-module-names`, `svelte/no-dom-manipulating`, `svelte/no-dupe-else-if-blocks`, `svelte/no-dupe-on-directives`, `svelte/no-dupe-style-properties`, `svelte/no-dupe-use-directives`, `svelte/no-dynamic-slot-name`, `svelte/no-export-load-in-svelte-module-in-kit-pages`, `svelte/no-extra-reactive-curlies`, `svelte/no-goto-without-base`, `svelte/no-ignored-unsubscribe`, `svelte/no-immutable-reactive-statements`, `svelte/no-inline-styles`, `svelte/no-inner-declarations`, `svelte/no-inspect`, `svelte/no-navigation-without-base`, `svelte/no-navigation-without-resolve`, `svelte/no-nested-style-tag`, `svelte/no-not-function-handler`, `svelte/no-object-in-text-mustaches`, `svelte/no-raw-special-elements`, `svelte/no-reactive-functions`, `svelte/no-reactive-literals`, `svelte/no-reactive-reassign`, `svelte/no-restricted-html-elements`, `svelte/no-shorthand-style-property-overrides`, `svelte/no-spaces-around-equal-signs-in-attribute`, `svelte/no-store-async`, `svelte/no-svelte-internal`, `svelte/no-target-blank`, `svelte/no-top-level-browser-globals`, `svelte/no-trailing-spaces`, `svelte/no-unknown-style-directive-property`, `svelte/no-unnecessary-state-wrap`, `svelte/no-unused-class-name`, `svelte/no-unused-props`, `svelte/no-unused-svelte-ignore`, `svelte/no-useless-children-snippet`, `svelte/no-useless-mustaches`, `svelte/prefer-attribute-interpolation`, `svelte/prefer-class-directive`, `svelte/prefer-const`, `svelte/prefer-derived-over-derived-by`, `svelte/prefer-destructured-store-props`, `svelte/prefer-style-directive`, `svelte/prefer-svelte-reactivity`, `svelte/prefer-writable-derived`, `svelte/require-each-key`, `svelte/require-event-dispatcher-types`, `svelte/require-event-prefix`, `svelte/require-optimized-style-attribute`, `svelte/require-store-callbacks-use-set-param`, `svelte/require-store-reactive-access`, `svelte/require-stores-init`, `svelte/shorthand-attribute`, `svelte/shorthand-directive`, `svelte/sort-attributes`, `svelte/spaced-html-comment`, `svelte/system`, `svelte/valid-compile`, `svelte/valid-each-key`, `svelte/valid-prop-names-in-kit-pages`, `svelte/valid-style-parse`

`svelte/valid-compile` and the `unused` message of `svelte/no-unused-svelte-ignore` run veslint's own port of the warnings and errors of the Svelte 5.63.0 compiler (no JavaScript engine); a `<style>` in Sass, Less, Stylus or PostCSS is not compiled (its contents are left out, as eslint-plugin-svelte does when it cannot transform them).

</details>

<details>
<summary><b>@eslint/css 2.0.1</b> (<code>.css</code> files): 15 rules</summary>

`css/font-family-fallbacks`, `css/no-duplicate-imports`, `css/no-duplicate-keyframe-selectors`, `css/no-empty-blocks`, `css/no-important`, `css/no-invalid-at-rule-placement`, `css/no-invalid-at-rules`, `css/no-invalid-named-grid-areas`, `css/no-invalid-properties`, `css/no-unmatchable-selectors`, `css/prefer-logical-properties`, `css/relative-font-units`, `css/selector-complexity`, `css/use-baseline`, `css/use-layers`

</details>

<details>
<summary><b>@slipher/eslint-plugin 1.1.0</b> (Seyfert bots): 15 rules</summary>

`seyfert/autocomplete-respond`, `seyfert/config-default-export`, `seyfert/context-menu-declare`, `seyfert/declare-description`, `seyfert/decorator-on-command`, `seyfert/decorator-target`, `seyfert/group-exists`, `seyfert/i18n-resolve-with-get`, `seyfert/no-deep-imports`, `seyfert/no-hanging-middleware`, `seyfert/no-method-destructure`, `seyfert/options-use-builders`, `seyfert/prefer-typed-group`, `seyfert/require-declare`, `seyfert/required-options-order`

</details>

<details>
<summary><b>@marcrock22/eslintcf</b> (its own rules): 4 rules</summary>

`marcrock/no-newline-if-body-class-empty`, `marcrock/numeric-separators`, `marcrock/prefer-at`, `marcrock/uppercase-first-class-letter`

</details>

What each version added is in the [changelog](CHANGELOG.md).

### How it is checked

Every rule passes all the cases of its own upstream tests, linted as TypeScript: 29,862 cases of typescript-eslint, 14,092 of ESLint, 14,962 of eslint-plugin-unicorn, 11,063 of @stylistic/eslint-plugin, 3,278 of eslint-plugin-perfectionist, 204 of @eslint-community/eslint-plugin-eslint-comments, 522 of eslint-plugin-promise, 2,384 of eslint-plugin-regexp, 3,435 of eslint-plugin-import-x, 427 of eslint-plugin-react-hooks and 1,693 of the React Compiler (each with three sets of options), 6,052 of eslint-plugin-react (the ones in Flow are left out), 14,977 of eslint-plugin-jsx-a11y, 459 of @slipher/eslint-plugin, 206 of @marcrock22/eslintcf, 10,085 of eslint-plugin-vue and 1,090 of eslint-plugin-svelte (their JavaScript cases with `lang="ts"`, with what ESLint gives for them). So does every rule of @eslint/css on its 1,167 cases (7 more, whose `customSyntax` has functions, are left out). On fixtures of its own, every rule gives exactly what ESLint gives: problems, messages, positions, fixes and suggestions. The rules are also compared with ESLint on real projects (a Discord bot, zod, recharts and the TypeScript compiler), and those of CSS on 24,730 stylesheets.

## VS Code extension

The extension shows the problems of the TypeScript and CSS files you open and type, underlined where ESLint would underline them. It offers their fixes and suggestions as quick fixes, adds a comment that disables a rule for a line, and has a fix-all action. A veslint server per workspace folder keeps the project loaded, so the text you type is linted in about 0.1 s. Its commands, settings and limits are in [its README](editors/vscode/README.md).

## Limits

- **TypeScript and CSS only.** JavaScript files are not linted, even in a project with `allowJs`, nor the JavaScript scripts of Vue and Svelte files. Files that ESLint lints in other languages (JSON, Markdown, HTML) are not linted either, with a warning for each language.
- **CSS files:** only `.css`, not `.scss`, `.less` or `.pcss`. With a `customSyntax` that has functions of a parser (tailwind-csstree), they are not linted, with a warning.
- **Vue files:** all 256 rules of eslint-plugin-vue. `<!-- eslint-disable -->` comments in a template work when `vue/comment-directive` is on, as with eslint-plugin-vue's processor. Two scripts that are not modules (no `import` or `export`) see each other's globals in veslint, where typescript-eslint has the other `.vue` files of the program as the text of the file.
- **Linux and macOS (arm64 and x64) and Windows x64.** Other platforms need a build from source, which is not tested there.
- **An `eslint.config.*` needs `bun`** to be read; the resolved configuration (`--print-config`) does not. A cached resolution is reused while the files and modules the configuration read and the environment variables it read stay the same: a configuration that depends on something else (the date, a file it lists but does not read, a new `tsconfig.json` a glob of `parserOptions.project` matches) needs `VESLINT_CONFIG_CACHE=0`.
- **The newest TypeScript syntax** may not be read yet: veslint warns when a file has syntax it does not understand, and some problems of that file may be missing.
- **Parsing errors:** a file ESLint's parser rejects is ESLint's fatal `Parsing error`, with the same text and position: the first error of TypeScript's parser, or else of the checks of typescript-estree. veslint's parser is that of TypeScript 7.1 and typescript-estree's that of 6.0, and on very few texts only one of them gives an error (`export type await = 1`, which ESLint accepts). Syntax only veslint's grammar does not read (see above) is linted on with a warning.
- **Plugins:** only the rules listed above. Rules of other plugins are skipped with a warning.
- **Files in no project:** a file in none of the projects typescript-eslint takes the types from is ESLint's fatal `Parsing error`, with typescript-eslint's message, and the other files are linted; with veslint's own JSON configuration (no `projectService` nor `project`), only when a rule needs types. A file of the default project of `allowDefaultProject` is linted with a program of its own, with the compiler options of `defaultProject`. The patterns are matched against those of the file's own configuration, where typescript-eslint uses the ones of the first configuration with the project service, and a `jsconfig.json` does not count as a project.

## Building from source

Requirements:

- [V](https://github.com/vlang/v) at commit `d64aefcd9659` with [`patches/v.patch`](patches/v.patch) (`tools/build-v.sh` builds it, from the vlang/vc commit `9fa34238aa72`).
- GCC (on macOS, the clang of Xcode's command line tools), `make`, `git`, `patch` and `npm`. npm only downloads two pinned binaries: TypeScript 7.1.2 and the tree-sitter 0.24.4 CLI.
- [Go](https://go.dev) 1.27 (with cgo): TypeScript is linked into veslint, built from the Go sources of the commit of TypeScript 7.1.2 (`tsgo/inproc/build.sh` fetches them into `build/upstream/typescript-go`). At run time veslint needs nothing else; `VESLINT_TSGO=process` runs the `tsc --api` binary of the npm package instead, over a pipe.

```sh
make deps            # TypeScript 7, tree-sitter and the patched TypeScript grammar
make build V=<v>     # ./veslint
make test V=<v>      # the tests (JOBS=<n> checks at once; the CPUs by default)
VESLINT_MATRIX=1 make test V=<v>   # also each rule alone on every fixture (before a release)
```

**Windows:** run `pwsh ./build-windows.ps1` with PowerShell 7, Git for Windows, MSYS2's UCRT64 gcc in `PATH` (`pacman -S mingw-w64-ucrt-x86_64-gcc`), Go 1.27 and Node.js. It builds V and the dependencies itself; the generated grammar is copied from a Linux checkout of the same commit (`build/tree-sitter-typescript`, which `make` writes).

## Changelog

See [CHANGELOG.md](CHANGELOG.md). Each version is also a [GitHub release](https://github.com/MARCROCK22/veslint/releases) with its binaries and the extension.
