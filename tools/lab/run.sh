#!/usr/bin/env bash
# tools/lab/run.sh OUT: runs the commands of a push of tools/lab.sh, those in the message of the last
# commit after its first line, in the machine of .github/workflows/lab.yml. They are lines of bash
# with these commands (a RULE is a directory of tests/rules: `unicorn/no-new-array`):
#
#   cases RULE...    writes tests/rules/RULE/upstream.json, the cases of the rule's own tests
#   eslint RULE...   prints what ESLint gives on the fixtures of the rule (cases.ts…), with its fixes
#   pin RULE...      writes expected.txt and fixes.txt with veslint and compares them with ESLint
#   upr RULE...      the cases of upstream.json with veslint, as RuleTester checks them
#   upcmp RULE...    ESLint and veslint on the same cases, line by line
#   rule RULE...     cases, pin, upr and upcmp
#   cross K/N        tests/rules/cross.sh, every rule on every fixture, on the K-th of N parts of them
#   tables           generates again what depends on the list of rules (schemas, names, phases…)
#   vtest FILE...    `v test`
#   ves ARGS...      ./veslint ARGS
#   #locks           (a comment for bash) before anything else, writes again the package-lock.json of
#                    each directory of tests/oracles from its package.json
#
# veslint is built (without optimizing, 2 minutes) before the first command that needs it; the V files
# of the branch are formatted first. OUT gets log.txt, what this prints, and changes.patch, what the
# commands changed in the files of the commit.
set -uo pipefail
cd "$(dirname "$0")/../.."
out=$1
mkdir -p "$out"
exec > >(tee "$out/log.txt") 2>&1
tmp=$(mktemp -d)
V=$PWD/vendor/v/v
NM=build/eval/spider-byte/node_modules
JOBS=$(nproc)
export JOBS V
failed=0
# A V built from its C sources has no libgc.a (the Makefile's TEST_VFLAGS): V compiles the collector.
bundled=()
[[ -f vendor/v/thirdparty/tcc/lib/libgc.a ]] || bundled=(-d use_bundled_libgc)

git log -1 --format=%B | tail -n +2 > "$tmp/message"
# The V files the branch changes, which tools/lab.sh lists: `#v FILE`.
mapfile -t v_files < <(sed -n 's/^#v //p' "$tmp/message")
grep -v '^#v ' "$tmp/message" > "$tmp/commands"

step() { # label command...: the command with its time
	local label=$1 start=$SECONDS code=0
	shift
	"$@" || code=$?
	echo "time   $label: $((SECONDS - start)) s"
	return $code
}

finish() { # code
	git add -A -N . 2> /dev/null
	git diff --binary > "$out/changes.patch"
	echo "changed: $(git diff --name-only | wc -l) files"
	if [[ $1 -eq 0 ]]; then echo 'LAB OK'; else echo 'LAB FAILED'; fi
	exit "$1"
}

built=''
build() {
	[[ -z $built ]] || return 0
	built=1
	if [[ ${#v_files[@]} -gt 0 ]]; then
		"$V" fmt -w "${v_files[@]}" > "$tmp/fmt" 2>&1 || cat "$tmp/fmt"
	fi
	local code=0
	step build "$V" "${bundled[@]}" -d gc_parallel_mark -cc gcc -cflags -DLARGE_CONFIG=1 -o veslint . > "$tmp/build" 2>&1 || code=1
	sed -E 's/\x1b\[[0-9;]*m//g' "$tmp/build" > "$out/build.txt"
	if [[ $code -ne 0 ]]; then
		grep -A8 -E ' error: |^cc: |C error' "$out/build.txt" | head -400
		echo "FAIL   veslint does not build: the last lines of V"
		tail -n 25 "$out/build.txt"
		finish 1
	fi
	grep -E '^time' "$out/build.txt"
	# `make veslint` (-prod) does not build with it, where this build only warns.
	if grep -A4 -F 'duplicate of a const name' "$out/build.txt"; then
		echo 'FAIL   a variable has the name of a constant of its module: make veslint does not build'
		failed=1
	fi
	# The warnings of the files of the branch.
	local file
	for file in "${v_files[@]}"; do
		grep -F -A5 "$file:" "$out/build.txt" | head -20
	done
	tests/rules/seyfert/setup.sh > /dev/null
}

fixtures_of() { # rule: its cases files
	find "tests/rules/$1" \( -name cases.ts -o -name cases.tsx -o -name cases.vue -o -name cases.svelte -o -name cases.css \) \
		-not -path '*/node_modules/*' | LC_ALL=C sort
}

each() { # function rule...: the function on each rule, JOBS at a time, what each prints together
	local f=$1 k=0 rule code=0 pids=() pid dir
	shift
	dir=$(mktemp -d -p "$tmp")
	for rule in "$@"; do
		while [[ $(jobs -rp | wc -l) -ge $JOBS ]]; do wait -n || true; done
		"$f" "$rule" > "$dir/$k" 2>&1 &
		pids+=($!)
		k=$((k + 1))
	done
	k=0
	for pid in "${pids[@]}"; do
		wait "$pid" || code=1
		cat "$dir/$k"
		k=$((k + 1))
	done
	return $code
}

eslint_on() { # rule prefix: ESLint's lines in prefix.txt and prefix.fixes.txt; other messages printed
	local rule=$1 o=$2 files others
	mapfile -t files < <(fixtures_of "$rule")
	if [[ ${#files[@]} -eq 0 ]]; then
		echo "FAIL   $rule: no cases.ts in tests/rules/$rule"
		return 1
	fi
	node "$NM/eslint/bin/eslint.js" --config tests/rules/eslint.reference.config.mjs --format json "${files[@]}" \
		> "$o.json" 2> "$o.err"
	if [[ ! -s $o.json ]]; then
		echo "FAIL   $rule: ESLint gives no results"
		head -40 "$o.err"
		return 1
	fi
	python3 tests/eslint_lines.py < "$o.json" | python3 tests/own_paths.py > "$o.all"
	grep -P "\t\Q$rule\E\t" "$o.all" | LC_ALL=C sort > "$o.txt"
	python3 tests/eslint_lines.py fixes < "$o.json" | python3 tests/own_paths.py | grep -P "\t\Q$rule\E\t" | LC_ALL=C sort > "$o.fixes.txt"
	others=$(grep -vP "\t\Q$rule\E\t" "$o.all" | head -10)
	if [[ -n $others ]]; then
		echo "FAIL   $rule: other messages of ESLint on its fixtures"
		echo "$others"
		return 1
	fi
}

eslint_rule() {
	local o code=0
	o=$(mktemp -d -p "$tmp")
	eslint_on "$1" "$o/eslint" || code=1
	echo "== ESLint on the fixtures of $1"
	cat "$o/eslint.fixes.txt" 2> /dev/null
	return $code
}
eslint() {
	local rule
	for rule in "$@"; do [[ ! -d tests/rules/$rule ]] || : >> "tests/rules/$rule/expected.txt"; done
	each eslint_rule "$@"
}

# lint_fixtures RULE OUT [--fixes]: veslint on the fixtures of the rule, grouped by their options.json
# as tests/run.sh does.
lint_fixtures() {
	local rule=$1 file=$2 mode=${3:-} key group_key='' group=() f o args options linter css group_css=''
	o=$(mktemp -d -p "$tmp")
	: > "$file"
	run_group() {
		[[ ${#group[@]} -gt 0 ]] || return 0
		args=(--rule "$rule")
		linter=''
		[[ $rule != @eslint-community/eslint-comments/* && $rule != unicorn/no-abusive-eslint-disable ]] || linter='"linterOptions": {"reportUnusedDisableDirectives": 0}, '
		if [[ -n $group_key || -n $linter ]]; then
			options='[]'
			[[ -z $group_key ]] || options=$(< "$group_key")
			options=${options#\[}
			[[ $options == ']' ]] || options=", $options"
			# A rule that is not for CSS alone lints a .css file where the configuration has its language.
			[[ -z $group_css ]] || linter+='"language": "css/css", '
			printf '{%s"rules": {"%s": ["error"%s}}' "$linter" "$rule" "$options" > "$o/config.json"
			args=(--config "$o/config.json")
		fi
		[[ -z $mode ]] || args+=("$mode")
		./veslint "${args[@]}" "${group[@]}" > "$o/out" 2> "$o/err"
		[[ $? -le 1 ]] || { echo "FAIL   $rule: veslint ends with an error"; head -20 "$o/err"; }
		python3 tests/own_paths.py < "$o/out" >> "$file"
		group=()
	}
	while read -r f; do
		key=$(dirname "$f")/options.json
		[[ -f $key ]] || key=''
		css=''
		[[ $f != *.css ]] || css=1
		if [[ $key != "$group_key" || $css != "$group_css" ]]; then
			run_group
			group_key=$key
			group_css=$css
		fi
		group+=("$f")
	done < <(fixtures_of "$rule")
	run_group
}

root_paths() { sed -E 's#"(\.\./){3,}(\.\.)?#"<root>/#g'; }

pin_rule() {
	local rule=$1 dir=tests/rules/$1 o code=0
	o=$(mktemp -d -p "$tmp")
	lint_fixtures "$rule" "$dir/expected.txt"
	lint_fixtures "$rule" "$dir/fixes.txt" --fixes
	eslint_on "$rule" "$o/eslint" || code=1
	[[ -f $o/eslint.txt ]] || return 1
	cp "$dir/fixes.txt" "$o/fixes.txt"
	# Its fixes have as many ../ as folders above this one: the file stays if only that changes.
	if [[ $rule == import-x/no-absolute-path ]] && git show "HEAD:$dir/fixes.txt" > "$o/before.txt" 2> /dev/null &&
		diff <(root_paths < "$o/before.txt") <(root_paths < "$dir/fixes.txt") > /dev/null; then
		cp "$o/before.txt" "$dir/fixes.txt"
	fi
	# A rule without findings has no fixes.txt.
	[[ -s $dir/fixes.txt ]] || rm -- "$dir/fixes.txt"
	if diff <(cat "$dir/expected.txt" "$dir/limitations.txt" 2> /dev/null | LC_ALL=C sort) "$o/eslint.txt" > "$o/diff" &&
		diff <(LC_ALL=C sort "$o/fixes.txt") "$o/eslint.fixes.txt" >> "$o/diff"; then
		echo "ok     $rule: $(wc -l < "$dir/expected.txt") findings on its fixtures, as ESLint"
	else
		echo "FAIL   $rule: its fixtures (< veslint, > ESLint)"
		head -60 "$o/diff"
		code=1
	fi
	return $code
}
pin() {
	local rule
	build
	# The reference configuration takes the rules from the directories with an expected.txt.
	for rule in "$@"; do [[ ! -d tests/rules/$rule ]] || : >> "tests/rules/$rule/expected.txt"; done
	step 'pin' each pin_rule "$@"
}

cases() {
	local code=0 plugin rules
	step 'cases' bun tools/gen_upstream_cases.mjs "$@" || code=1
	# The cases of Vue and Svelte as TypeScript, upstream.ts.json.
	for plugin in vue svelte; do
		mapfile -t rules < <(printf '%s\n' "$@" | grep "^$plugin/")
		[[ ${#rules[@]} -eq 0 ]] || step "cases of $plugin as TypeScript" node "tests/rules/$plugin/upstream_ts.mjs" "${rules[@]}" || code=1
	done
	return $code
}

upstream_fixtures() { # rule: makes the directory its upstream cases are linted in, and prints it
	local setup=tests/upstream/setup.sh dir
	case $1 in
		seyfert/*) setup=tests/upstream/seyfert/setup.sh ;;
		import-x/*) setup=tests/upstream/import-x/setup.sh ;;
		vue/*) setup=tests/upstream/vue/setup.sh ;;
		svelte/*)
			echo build/upstream/svelte/packages/eslint-plugin-svelte/tests/fixtures/rules
			return
			;;
		css/*)
			dir=$(mktemp -d -p "$tmp")/fixtures
			mkdir -p "$dir"
			echo "$dir"
			return
			;;
	esac
	dir=$(mktemp -d -p "$tmp")/fixtures
	"$setup" "$dir" 1>&2
	echo "$dir"
}

upr_rule() {
	local rule=$1 o code=0
	o=$(mktemp -d -p "$tmp")
	python3 tests/upstream_check.py ./veslint "$(upstream_fixtures "$rule")" "$o/configs" "$rule" > "$o/out" 2>&1 || code=1
	if [[ $code -eq 0 ]]; then
		tail -1 "$o/out" | sed "s|^|ok     $rule: |"
	else
		echo "FAIL   $rule: its own tests"
		grep -v '^ok' "$o/out" | head -120
	fi
	return $code
}
# The packages of the clone of eslint-plugin-vue, which the generator links: ESLint's cases of vue/*
# need them, and the wrapper rules, in veslint too, take @stylistic/eslint-plugin from there (without
# it, ESLint core's rule).
vue_packages() {
	local rule
	for rule in "$@"; do
		if [[ $rule == vue/* && ! -d build/upstream/vue/node_modules/@stylistic/eslint-plugin ]]; then
			bun tools/gen_upstream_cases.mjs "$rule" > /dev/null
		fi
	done
}
upr() {
	build
	vue_packages "$@"
	step 'upr' each upr_rule "$@"
}

upcmp_rule() {
	local rule=$1 o dir code=0
	o=$(mktemp -d -p "$tmp")
	dir=$(upstream_fixtures "$rule")
	case $rule in
		vue/* | svelte/*)
			node "tests/rules/${rule%%/*}/upstream_ts.mjs" --check --out "$o/eslint" "$rule" > "$o/eslint.out" 2>&1 || code=1
			;;
		*) node tests/rules/upstream_eslint.mjs "$dir" "$o/eslint" "$rule" > "$o/eslint.out" 2>&1 || code=1 ;;
	esac
	if [[ $code -ne 0 ]]; then
		echo "FAIL   $rule: ESLint does not give what its tests expect"
		grep -v '^ok' "$o/eslint.out" | head -60
	fi
	python3 tests/upstream_check.py ./veslint "$dir" "$o/configs" --lines "$o/veslint.txt" "$rule" > /dev/null 2>&1
	if python3 tests/upstream_compare.py "$o/eslint" "$o/veslint.txt" "$rule" > "$o/compare" 2>&1; then
		tail -1 "$o/compare" | sed "s|^|ok     $rule: |"
	else
		echo "FAIL   $rule: the cases of its tests, veslint against ESLint"
		head -80 "$o/compare"
		code=1
	fi
	return $code
}
upcmp() {
	build
	vue_packages "$@"
	step 'upcmp' each upcmp_rule "$@"
}

rule() {
	local code=0
	cases "$@" || code=1
	pin "$@" || code=1
	upr "$@" || code=1
	upcmp "$@" || code=1
	return $code
}

tables() {
	build
	local code=0 script arguments
	for script in gen_rule_schemas gen_eslint_rule_names gen_config_schema gen_rule_phases gen_rule_option_cases; do
		arguments=()
		[[ $script != gen_rule_phases ]] || arguments=("$JOBS")
		step "$script" node "tools/$script.mjs" "${arguments[@]}" > "$tmp/$script" 2>&1 || {
			code=1
			echo "FAIL   $script"
		}
		tail -15 "$tmp/$script"
	done
	return $code
}

cross() {
	build
	CROSS_PART=${1:-1/1} step "cross ${1:-1/1}" tests/rules/cross.sh
}

vtest() { "$V" "${bundled[@]}" -cc gcc test "$@"; }

ves() {
	build
	./veslint "$@"
}

echo '--- commands'
cat "$tmp/commands"
echo '---'
trap 'failed=1' ERR
# shellcheck disable=SC1091
source "$tmp/commands"
trap - ERR
finish $failed
