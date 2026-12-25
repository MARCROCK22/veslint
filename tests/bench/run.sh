#!/usr/bin/env bash
# Benchmark of veslint against ESLint + typescript-eslint, oxlint (with oxlint-tsgolint for the rules
# that need types) and Biome, on the sources of real projects. Not part of
# `make test`; the README's "Speed" section shows its results (tools/bench_chart.mjs draws them).
#
#   tests/bench/run.sh                     # zod, recharts, the TypeScript compiler and the stylesheets
#   tests/bench/run.sh zod                 # one project
#   VESLINT=/a/veslint tests/bench/run.sh  # another veslint than the one of the checkout (a release)
#   RUNS=10 WARMUP=2 tests/bench/run.sh    # hyperfine's runs and warmup runs (5 and 1)
#   EDITS=20 tests/bench/run.sh            # edits timed in the editor case (10)
#   PREPARE=1 tests/bench/run.sh zod       # only the configurations, the project and its list of files
#                                          # (build/bench/results/zod.files), for tests/bench/profile.sh
#
# Four sets of rules:
#   - syntactic: rules without type information, the ones of @eslint/js's and typescript-eslint's
#     `recommended` that every tool has (tests/bench/syntactic-rules.json, made by
#     tools/bench_rules.mjs: 56 of 69; Biome's names are the ones `biome migrate eslint` gives);
#   - floating: @typescript-eslint/no-floating-promises alone, which every tool has (Biome's
#     nursery/noFloatingPromises, which infers types itself, without TypeScript);
#   - typed: the 23 rules of typescript-eslint's recommendedTypeChecked that need types (Biome has 3
#     of them: it is left out);
#   - css: the `recommended` rules of @eslint/css on published stylesheets (`stylesheets`, the packages
#     of tests/oracles/css-corpus), which ESLint and veslint have: oxlint does not read CSS, and Biome's
#     rules for it are others.
# Every tool lints the same files with the same tsconfig.json (oxlint takes the tsconfig.json closest
# to each file, so the projects are copied, with hard links, into build/bench/projects with one
# tsconfig.json each) and its default number of threads. ESLint and veslint read the same
# eslint.config.mjs; ESLint uses typescript-eslint's project service, veslint tsgo, oxlint tsgolint,
# Biome its own inference.
#
# The editor case (tests/bench/server.py), for every set but floating: each tool's long-lived
# process (veslint --server, ESLint kept alive as the VS Code extension keeps it, oxlint --lsp, Biome
# lsp-proxy) opens one large file of the project, then the file is edited EDITS times (unsaved text)
# and each edit is timed until its problems come back.
#
# It needs hyperfine, node, bun and the packages of `tests/oracles/setup.sh eval css-deps css-corpus`;
# the projects are those of tests/eval_project.sh, and the other tools those of tests/bench/package.json
# (both installed here when missing). It writes build/bench/results/ and build/bench/results.json.
# tests/bench/lab.sh measures a release in GitHub Actions, a machine for each project.
set -euo pipefail
cd "$(dirname "$0")/../.."
ROOT=$(pwd)
BENCH=$ROOT/build/bench
OUT=$BENCH/results
RUNS=${RUNS:-5}
WARMUP=${WARMUP:-1}
EDITS=${EDITS:-10}
ESLINT_DIR=$ROOT/build/eval/spider-byte/node_modules
PROJECTS=("$@")
[[ ${#PROJECTS[@]} -gt 0 ]] || PROJECTS=(zod recharts typescript stylesheets)
export VESLINT=${VESLINT:-$ROOT/veslint}

[[ -n ${PREPARE:-} ]] || command -v hyperfine > /dev/null || { echo "hyperfine is needed" >&2; exit 2; }
[[ -n ${PREPARE:-} || -x $VESLINT ]] || { echo "build veslint first (make veslint)" >&2; exit 2; }
if [[ ! -x $BENCH/node_modules/.bin/oxlint ]]; then
	mkdir -p "$BENCH"
	cp tests/bench/package.json tests/bench/package-lock.json "$BENCH/"
	(cd "$BENCH" && npm ci --no-audit --no-fund)
fi
BIN=$BENCH/node_modules/.bin
export OXLINT_TSGOLINT_PATH=$BENCH/node_modules/@oxlint-tsgolint/linux-x64/tsgolint
# veslint reads the same eslint.config.mjs as ESLint, through bun and that ESLint; it caches the
# resolved configuration, so the timed runs (after hyperfine's warmup) reuse it, as an editor or a
# second run does.
export VESLINT_ESLINT_DIR=$ROOT/build/eval/spider-byte
mkdir -p "$OUT" "$BENCH/projects"

# The configurations of each set of rules, one per tool.
for set in syntactic floating typed; do
	mkdir -p "$BENCH/configs/$set"
	node - "$ESLINT_DIR" "$BENCH/configs/$set" "$set" "$ROOT/tests/bench/syntactic-rules.json" << 'JS'
const { createRequire } = require('node:module');
const fs = require('node:fs');
const path = require('node:path');
const [eslintDir, dir, set, syntacticFile] = process.argv.slice(2);
const plugin = createRequire(path.join(eslintDir, 'typescript-eslint/package.json'))('@typescript-eslint/eslint-plugin');
// [ESLint id, setting, oxlint name, Biome's rules ({ "<group>/<rule>": setting })].
const typed = rule => [rule, 'error', `typescript/${rule.slice('@typescript-eslint/'.length)}`, {}];
const rules = set === 'syntactic'
  ? JSON.parse(fs.readFileSync(syntacticFile, 'utf8')).rules.map(r => [r.eslint, r.eslintSetting, r.oxlint, r.biome])
  : set === 'floating'
    ? [[...typed('@typescript-eslint/no-floating-promises').slice(0, 3), { 'nursery/noFloatingPromises': 'error' }]]
    : Object.keys(plugin.configs['recommended-type-checked-only'].rules).filter(rule => rule.startsWith('@typescript-eslint/')).sort().map(typed);
const write = (file, value) => fs.writeFileSync(path.join(dir, file), JSON.stringify(value, null, 1) + '\n');
write('rules.json', { rules: Object.fromEntries(rules.map(([id, setting]) => [id, setting])) });
write('.oxlintrc.json', {
  // typeAware: what --type-aware does on the command line, here also for the language server.
  ...(set === 'syntactic' ? {} : { options: { typeAware: true } }),
  categories: { correctness: 'off' },
  plugins: ['typescript'],
  rules: Object.fromEntries(rules.map(([, setting, name]) => [name, setting])),
});
const biomeRules = { preset: 'none' };
for (const [, , , biome] of rules) {
  for (const [name, setting] of Object.entries(biome)) {
    const [group, rule] = name.split('/');
    (biomeRules[group] ??= {})[rule] = setting;
  }
}
write('biome.json', {
  formatter: { enabled: false },
  assist: { enabled: false },
  vcs: { enabled: false },
  files: { includes: ['src/**'] },
  linter: { enabled: true, rules: biomeRules },
});
// The rules without types are linted as a project of typescript-eslint's `recommended` does: no
// type information.
const parserOptions = set === 'syntactic' ? '{}' : '{ projectService: true, tsconfigRootDir: process.cwd() }';
fs.writeFileSync(path.join(dir, 'eslint.config.mjs'), `import fs from 'node:fs';
import tseslint from ${JSON.stringify(path.join(eslintDir, 'typescript-eslint/dist/index.js'))};
const { rules } = JSON.parse(fs.readFileSync(new URL('./rules.json', import.meta.url), 'utf8'));
export default [{
  files: ['**/*.ts', '**/*.tsx'],
  languageOptions: { parser: tseslint.parser, parserOptions: ${parserOptions} },
  plugins: { '@typescript-eslint': tseslint.plugin },
  rules,
}];
`);
JS
done
mkdir -p "$BENCH/configs/css"
cat > "$BENCH/configs/css/eslint.config.mjs" << JS
import css from '$ROOT/build/upstream/css-deps/node_modules/@eslint/css/dist/index.js';
export default [{ files: ['**/*.css'], plugins: { css }, language: 'css/css', rules: css.configs.recommended.rules }];
JS

# The stylesheets of the packages of css-corpus, but the minified ones and the tests of a parser.
stylesheets() {
	local from=$ROOT/build/upstream/css-corpus/node_modules file
	[[ -d $from ]] || { echo "build/upstream/css-corpus is missing: tests/oracles/setup.sh css-corpus" >&2; exit 2; }
	DIR=$BENCH/projects/stylesheets
	rm -rf "$DIR/src"
	(cd "$from" && find . -type f -name '*.css' -not -name '*.min.css' -not -path './postcss-parser-tests/*') | while read -r file; do
		mkdir -p "$DIR/src/$(dirname "$file")"
		cp "$from/$file" "$DIR/src/$file"
	done
}

# The copy of a project (hard links) whose tsconfig.json is the one tests/eval_project.sh lints it
# with, and no other tsconfig.json under its sources.
prepare() {
	local project=$1 source=$ROOT/build/eval/$1 copy=$BENCH/projects/$1
	if [[ $project == stylesheets ]]; then
		stylesheets
		return
	fi
	[[ -d $source ]] || PREPARE=1 "$ROOT/tests/eval_project.sh" "$project"
	[[ -d $copy ]] || cp -al "$source" "$copy"
	case $project in
	zod) DIR=$copy/packages/zod ;;
	*) DIR=$copy ;;
	esac
	rm -f "$DIR/tsconfig.json"
	cp "$DIR/tsconfig.veslint.json" "$DIR/tsconfig.json"
	if [[ $project == typescript ]]; then
		find "$DIR/src" -name tsconfig.json -delete
	fi
	# Biome reads the biome.json of the project (from it, its scanner builds the module graph its
	# type inference needs; with --config-path it does not): the copy's own Biome configurations go.
	find "$copy" -maxdepth 3 -name 'biome.json*' -not -path '*/node_modules/*' -delete
}

# The file of the editor case.
edited() {
	case $1 in
	zod) echo src/v4/core/schemas.ts ;;
	recharts) echo src/state/selectors/axisSelectors.ts ;;
	typescript) echo src/compiler/parser.ts ;;
	stylesheets) echo src/bootstrap/dist/css/bootstrap.css ;;
	esac
}

# The files tests/eval_project.sh lints.
sources() {
	case $1 in
	zod) find src -name '*.ts' -not -name '*.test.ts' -not -path '*/tests/*' -not -path '*/benchmarks/*' | LC_ALL=C sort ;;
	recharts) find src \( -name '*.ts' -o -name '*.tsx' \) -not -name '*.d.ts' | LC_ALL=C sort ;;
	typescript) find src -name '*.ts' -not -path 'src/lib/*' -not -name '*.d.ts' | LC_ALL=C sort ;;
	stylesheets) find src -type f -name '*.css' | LC_ALL=C sort ;;
	esac
}

for project in "${PROJECTS[@]}"; do
	prepare "$project"
	cd "$DIR"
	mapfile -t FILES < <(sources "$project")
	if [[ -n ${PREPARE:-} ]]; then
		printf '%s\n' "$DIR" "${FILES[@]}" > "$OUT/$project.files"
		cd "$ROOT"
		continue
	fi
	lines=$(cat "${FILES[@]}" | wc -l)
	edited_file=$(edited "$project")
	echo "{\"project\": \"$project\", \"files\": ${#FILES[@]}, \"lines\": $lines, \"edited\": \"$edited_file\", \"editedLines\": $(wc -l < "$edited_file")}" > "$OUT/$project.json"
	sets=(syntactic floating typed)
	[[ $project != stylesheets ]] || sets=(css)
	for set in "${sets[@]}"; do
		C=$BENCH/configs/$set
		type_aware=--type-aware
		[[ $set == syntactic ]] && type_aware=''
		# The language servers read the configuration of the workspace.
		if [[ $set != css ]]; then
			cp "$C/biome.json" "$DIR/biome.json"
			cp "$C/.oxlintrc.json" "$DIR/.oxlintrc.json"
		fi
		declare -A COMMANDS=(
			[eslint]="node $ESLINT_DIR/eslint/bin/eslint.js --config $C/eslint.config.mjs --format json ${FILES[*]}"
			[veslint]="$VESLINT --config $C/eslint.config.mjs ${FILES[*]}"
			[oxlint]="$BIN/oxlint $type_aware -c $C/.oxlintrc.json --format json ${FILES[*]}"
		)
		tools=(eslint veslint)
		[[ $set == css ]] || tools+=(oxlint)
		if [[ $set == syntactic || $set == floating ]]; then
			COMMANDS[biome]="$BIN/biome lint --reporter=json --max-diagnostics=none ${FILES[*]}"
			tools+=(biome)
		fi
		# One run each for the problems and the memory of the whole process tree.
		for tool in "${tools[@]}"; do
			# shellcheck disable=SC2086
			python3 "$ROOT/tests/bench/tree_memory.py" "$OUT/$project-$set-$tool.out" ${COMMANDS[$tool]} > "$OUT/$project-$set-$tool.memory"
		done
		for tool in "${tools[@]}"; do
			python3 "$ROOT/tests/bench/parity.py" "$DIR" "$OUT/$project-$set-eslint.out" "$tool" "$OUT/$project-$set-$tool.out" "$ROOT/tests/bench/syntactic-rules.json" > "$OUT/$project-$set-$tool.parity"
		done
		args=()
		for tool in "${tools[@]}"; do args+=(-n "$tool" "${COMMANDS[$tool]}"); done
		echo "${tools[*]}" > "$OUT/$project-$set.tools"
		hyperfine -N -i --warmup "$WARMUP" --runs "$RUNS" --export-json "$OUT/$project-$set.hyperfine.json" "${args[@]}"
		if [[ $set != floating ]]; then
			for tool in "${tools[@]}"; do
				echo "editor case: $project $set $tool"
				python3 "$ROOT/tests/bench/server.py" "$tool" "$DIR" "$C" "$(edited "$project")" "$set" "$EDITS" > "$OUT/$project-$set-$tool.server.json"
			done
		fi
		unset COMMANDS
	done
	cd "$ROOT"
done
[[ -z ${PREPARE:-} ]] || exit 0

# build/bench/results.json: the machine, the versions and every measure.
node - "$ROOT" "$OUT" "$BENCH/results.json" "$VESLINT" << 'JS'
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { execFileSync } = require('node:child_process');
const [root, out, file, veslint] = process.argv.slice(2);
const version = (pkg, base) => JSON.parse(fs.readFileSync(path.join(base, pkg, 'package.json'), 'utf8')).version;
const eslint = path.join(root, 'build/eval/spider-byte/node_modules');
const bench = path.join(root, 'build/bench/node_modules');
const results = [];
for (const name of fs.readdirSync(out).filter(f => f.endsWith('.hyperfine.json')).sort()) {
  const [project, set] = name.replace('.hyperfine.json', '').split('-');
  // hyperfine's results are in the order of the commands, which is the order of the tools.
  const tools = fs.readFileSync(path.join(out, `${project}-${set}.tools`), 'utf8').trim().split(' ');
  for (const [i, r] of JSON.parse(fs.readFileSync(path.join(out, name), 'utf8')).results.entries()) {
    const stem = path.join(out, `${project}-${set}-${tools[i]}`);
    const [problems, matching, eslintProblems] = fs.readFileSync(`${stem}.parity`, 'utf8').trim().split(' ').map(Number);
    results.push({
      project, set, tool: tools[i],
      // hyperfine 2's summary: wall-clock and CPU time (user + system) in seconds.
      mean: r.summary.time_wall_clock.mean, stddev: r.summary.time_wall_clock.stddev,
      median: r.summary.time_wall_clock.median, min: r.summary.time_wall_clock.min, max: r.summary.time_wall_clock.max,
      cpu: r.summary.time_cpu.mean, runs: r.summary.time_wall_clock.count,
      memoryMiB: Number(fs.readFileSync(`${stem}.memory`, 'utf8').trim()),
      problems, matching, eslintProblems,
    });
    // The editor case: the first answer of the long-lived process and the median of the edits.
    if (fs.existsSync(`${stem}.server.json`)) {
      const server = JSON.parse(fs.readFileSync(`${stem}.server.json`, 'utf8'));
      const edits = [...server.edits_ms].sort((a, b) => a - b);
      results.at(-1).server = {
        firstMs: server.first_ms, editMedianMs: edits[Math.floor(edits.length / 2)], editMaxMs: edits.at(-1),
        edits: edits.length, problems: server.problems, memoryMiB: server.memoryMiB,
      };
    }
  }
}
const projects = Object.fromEntries(fs.readdirSync(out).filter(f => /^[a-z]+\.json$/.test(f)).map(f => {
  const p = JSON.parse(fs.readFileSync(path.join(out, f), 'utf8'));
  return [p.project, { files: p.files, lines: p.lines, edited: p.edited, editedLines: p.editedLines }];
}));
fs.writeFileSync(file, JSON.stringify({
  date: new Date().toISOString().slice(0, 10),
  machine: { cpu: os.cpus()[0].model, cpus: os.cpus().length, memoryGiB: Math.round(os.totalmem() / 2 ** 30), os: `${os.type()} ${os.release()}`, node: process.version },
  versions: {
    veslint: execFileSync(veslint, ['--version'], { encoding: 'utf8' }).trim().split(' ').pop(),
    tsgo: version('typescript', path.join(root, 'node_modules')),
    '@eslint/css': version('@eslint/css', path.join(root, 'build/upstream/css-deps/node_modules')),
    eslint: version('eslint', eslint), 'typescript-eslint': version('typescript-eslint', eslint), typescript: version('typescript', eslint),
    oxlint: version('oxlint', bench), 'oxlint-tsgolint': version('oxlint-tsgolint', bench), biome: version('@biomejs/biome', bench),
  },
  projects, results,
}, null, 1) + '\n');
console.log(`${file}: ${results.length} measures`);
JS
