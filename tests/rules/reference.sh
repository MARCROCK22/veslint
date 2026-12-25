#!/usr/bin/env bash
# Validates tests/rules/<rule>/expected.txt (the exact output of veslint) against the reference
# implementation, typescript-eslint 8.77.0 (and @slipher/eslint-plugin 1.1.0 for the `seyfert/*`
# rules): its findings on each cases.ts or cases.tsx (position, rule, messageId and full message
# text) must be the expected ones plus those listed in limitations.txt (cases the reference reports
# and veslint does not, documented in internals.md). Where a rule has a fixes.txt (the output of
# veslint with --fixes), its lines must be the reference's findings with the fix and the
# suggestions of each one (range in UTF-16 units and text) and where it ends (endLine, endColumn).
# Needs the build/eval dependencies, installed by tests/eval_spider_byte.sh, and build/upstream/seyfert
# (tests/upstream/README.md), which tests/rules/seyfert/setup.sh links next to the seyfert fixtures.
# ESLint and veslint run JOBS processes at a time (the CPUs by default), as in tests/run.sh.
set -uo pipefail
cd "$(dirname "$0")/../.."
NM=build/eval/spider-byte/node_modules
[[ -d $NM/typescript-eslint ]] || { echo "build/eval dependencies are missing: run tests/eval_spider_byte.sh"; exit 2; }
tests/rules/seyfert/setup.sh || exit 2
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
JOBS=${JOBS:-$(nproc 2> /dev/null || echo 2)}
[[ $JOBS -ge 1 ]] || JOBS=1
# throttle waits until fewer than JOBS background jobs run.
throttle() {
	while [[ $(jobs -rp | wc -l) -ge $JOBS ]]; do
		wait -n
	done
}
reference_of() { # tag files...: ESLint's lines on the files, in reference.<tag>.txt and reference.<tag>.fixes.txt
	local tag=$1
	shift
	node "$NM/eslint/bin/eslint.js" --config tests/rules/eslint.reference.config.mjs --format json \
		"$@" > "$TMP/eslint.$tag.json" 2> "$TMP/eslint.$tag.err"
	if [[ ! -s "$TMP/eslint.$tag.json" ]]; then
		{ echo "FAIL   ESLint produced no results"; cat "$TMP/eslint.$tag.err"; } > "$TMP/eslint.$tag.failed"
		return
	fi
	python3 tests/eslint_lines.py < "$TMP/eslint.$tag.json" | python3 tests/own_paths.py > "$TMP/reference.$tag.txt"
	python3 tests/eslint_lines.py fixes < "$TMP/eslint.$tag.json" | python3 tests/own_paths.py > "$TMP/reference.$tag.fixes.txt"
}
# A group has at most REFERENCE_GROUP_SIZE files: with the project service, typescript-eslint 8.72
# keeps a program for each fixture directory it opens (about 45 MB each), and 50 of them already
# exhaust ESLint's 2 GB heap; 15 take about 1 GB.
REFERENCE_GROUP_SIZE=${REFERENCE_GROUP_SIZE:-15}
reference_in_groups() { # tag files...: reference_of on groups of consecutive files, JOBS at a time, in the background
	local tag=$1
	shift
	local files=("$@") size k
	[[ ${#files[@]} -gt 0 ]] || return 0
	size=$(((${#files[@]} + JOBS - 1) / JOBS))
	[[ $size -le $REFERENCE_GROUP_SIZE ]] || size=$REFERENCE_GROUP_SIZE
	for ((k = 0; k * size < ${#files[@]}; k++)); do
		throttle
		reference_of "$tag.$k" "${files[@]:k*size:size}" &
	done
}
# ESLint processes for the fixtures of the typescript-eslint rules, others for those of ESLint core
# and others for those of the seyfert/* rules, each with a group of consecutive files (the fixtures
# of a rule, with their tsconfig.json, stay together). In a single process with more of them, V8 (Node
# 26.13.0) stops matching an alternation in a regexp modifier group with the `u` flag at some point
# of the run: `/^(?i:get|set)\p{Lu}/u` of naming-convention's regex fixture no longer matches
# `SetÉtat`, which it matches in a new process (and in veslint).
mapfile -t all_cases < <(find tests/rules -name cases.ts -o -name cases.tsx -o -name cases.vue -o -name cases.svelte -o -name cases.css | sort)
# ESLint's lines of a rule directory are kept in build/eslint-cache/reference under the key of its
# files, this configuration and the versions of ESLint and its plugins (tests/rules/eslint_cache.mjs):
# ESLint lints only the cases of the directories without them.
REFERENCE_CACHE=build/eslint-cache/reference
node tests/rules/eslint_cache.mjs plan tests/rules/eslint.reference.config.mjs tests/eslint_lines.py \
	tests/rules/eslint_cache.mjs -- "${all_cases[@]}" > "$TMP/plan.tsv" || exit 2
cases=()
: > "$TMP/reference.cached"
: > "$TMP/reference.fixes.cached"
: > "$TMP/plan.linted"
declare -A cached_dir=()
while IFS=$'\t' read -r file dir key; do
	if [[ -n $key && -n ${cached_dir[$dir]:-} ]]; then
		continue
	elif [[ -n $key && -f $REFERENCE_CACHE/$key.txt && -f $REFERENCE_CACHE/$key.fixes.txt ]]; then
		cached_dir[$dir]=1
		cat "$REFERENCE_CACHE/$key.txt" >> "$TMP/reference.cached"
		cat "$REFERENCE_CACHE/$key.fixes.txt" >> "$TMP/reference.fixes.cached"
	else
		cases+=("$file")
		printf '%s\t%s\t%s\n' "$file" "$dir" "$key" >> "$TMP/plan.linted"
	fi
done < "$TMP/plan.tsv"
echo "ESLint lints ${#cases[@]} of the ${#all_cases[@]} fixtures (the others: $REFERENCE_CACHE)"
mapfile -t seyfert_cases < <(printf '%s\n' "${cases[@]}" | grep '^tests/rules/seyfert/')
mapfile -t ts_cases < <(printf '%s\n' "${cases[@]}" | grep '^tests/rules/@typescript-eslint/')
mapfile -t core_cases < <(printf '%s\n' "${cases[@]}" | grep -v '^tests/rules/seyfert/\|^tests/rules/@typescript-eslint/')
[[ ${#cases[@]} -gt 0 ]] || { seyfert_cases=(); ts_cases=(); core_cases=(); }
reference_in_groups ts "${ts_cases[@]}"
reference_in_groups core "${core_cases[@]}"
reference_in_groups seyfert "${seyfert_cases[@]}"
wait
if compgen -G "$TMP/eslint.*.failed" > /dev/null; then
	cat "$TMP"/eslint.*.failed
	exit 1
fi
find "$TMP" -maxdepth 1 -name 'reference.*.txt' ! -name '*.fixes.txt' -exec cat {} + > "$TMP/reference.linted"
find "$TMP" -maxdepth 1 -name 'reference.*.fixes.txt' -exec cat {} + > "$TMP/reference.fixes.linted"
node tests/rules/eslint_cache.mjs store "$REFERENCE_CACHE" .txt "$TMP/reference.linted" "$TMP/plan.linted" &&
	node tests/rules/eslint_cache.mjs store "$REFERENCE_CACHE" .fixes.txt "$TMP/reference.fixes.linted" "$TMP/plan.linted" || exit 2
cat "$TMP/reference.cached" "$TMP/reference.linted" > "$TMP/reference.txt"
cat "$TMP/reference.fixes.cached" "$TMP/reference.fixes.linted" > "$TMP/reference.fixes.txt"
fail=0
# A rule's directory is tests/rules/<rule id>, the one with an expected.txt.
mapfile -t rule_dirs < <(find tests/rules -name expected.txt | sed 's|/expected\.txt$||' | sort)
for dir in "${rule_dirs[@]}"; do
	rule=${dir#tests/rules/}
	grep -P "^tests/rules/${rule}/(.+/)?cases\.(?:tsx?|vue|svelte|css):.*\t${rule}\t" "$TMP/reference.txt" | sort > "$TMP/ref.txt"
	cat "$dir/expected.txt" "$dir/limitations.txt" 2> /dev/null | sort > "$TMP/expected.txt"
	known=$(cat "$dir/limitations.txt" 2> /dev/null | wc -l)
	if diff -u "$TMP/ref.txt" "$TMP/expected.txt" > "$TMP/diff.txt"; then
		echo "ok     $rule: $(wc -l < "$TMP/ref.txt") ESLint findings ($known known limitations)"
	else
		echo "FAIL   $rule: expected.txt + limitations.txt do not match ESLint"
		cat "$TMP/diff.txt"
		fail=1
	fi
	if [[ -f $dir/fixes.txt ]]; then
		grep -P "^tests/rules/${rule}/(.+/)?cases\.(?:tsx?|vue|svelte|css):.*\t${rule}\t" "$TMP/reference.fixes.txt" | sort > "$TMP/ref.txt"
		# fixes.known.txt: where veslint fixes on purpose otherwise than the reference, pairs of
		# lines `eslint<TAB><its line>` and `veslint<TAB><veslint's line>` (documented in internals.md);
		# an empty line of veslint's: it does not report that finding on purpose (limitations.txt).
		if [[ -f $dir/fixes.known.txt ]]; then
			python3 - "$dir/fixes.known.txt" "$TMP/ref.txt" <<'PY'
import sys
pairs = [line.rstrip('\n') for line in open(sys.argv[1], encoding='utf-8') if line.strip() and not line.startswith('#')]
swap = {}
for eslint, veslint in zip(pairs[0::2], pairs[1::2]):
    assert eslint.startswith('eslint\t') and veslint.startswith('veslint\t'), (eslint, veslint)
    swap[eslint[len('eslint\t'):]] = veslint[len('veslint\t'):]
lines = open(sys.argv[2], encoding='utf-8').read().splitlines()
missing = [k for k in swap if k not in lines]
if missing:
    sys.exit(f'fixes.known.txt: the reference no longer gives {missing}')
open(sys.argv[2], 'w', encoding='utf-8').write(''.join(swap.get(line, line) + '\n' for line in lines if swap.get(line, line)))
PY
			sort "$TMP/ref.txt" -o "$TMP/ref.txt"
		fi
		# The fixes of import-x/no-absolute-path go up to the root of the file system: as many `../` as
		# the folders this one is in, which the comparison takes as `<root>/` (as tests/run.sh).
		root='s#^##'
		[[ $rule == import-x/no-absolute-path ]] && root='s#"(\.\./){3,}(\.\.)?#"<root>/#g'
		if sed -E "$root" "$dir/fixes.txt" | sort | diff -u <(sed -E "$root" "$TMP/ref.txt" | sort) - > "$TMP/diff.txt"; then
			echo "ok     $rule: fixes and suggestions of $(grep -cP '\t(fix|suggestion)\t' "$TMP/ref.txt") findings"
		else
			echo "FAIL   $rule: fixes.txt does not match ESLint"
			cat "$TMP/diff.txt"
			fail=1
		fi
	fi
done
# tests/directives: the comments that configure ESLint, with the rules of its rules.json in both
# tools (which directive comments are unused depends on the rules that run).
mapfile -t directive_files < <(find tests/directives -name '*.ts' | sort)
node "$NM/eslint/bin/eslint.js" --config tests/directives/eslint.config.mjs --format json \
	"${directive_files[@]}" > "$TMP/directives.json" 2> "$TMP/directives.err"
if [[ -s "$TMP/directives.json" ]] && python3 tests/eslint_lines.py fixes < "$TMP/directives.json" | sort > "$TMP/ref.txt" &&
	sort tests/directives/expected.txt | diff -u "$TMP/ref.txt" - > "$TMP/diff.txt"; then
	echo "ok     directives: $(wc -l < "$TMP/ref.txt") ESLint messages"
else
	echo "FAIL   tests/directives/expected.txt does not match ESLint"
	cat "$TMP/diff.txt" "$TMP/directives.err"
	fail=1
fi
# tests/fix: the text `eslint --fix` leaves (expected/) and the messages that remain.
node "$NM/eslint/bin/eslint.js" --config tests/fix/eslint.config.mjs --fix-dry-run --format json \
	tests/fix/cases.ts > "$TMP/fix.json" 2> "$TMP/fix.err"
if [[ -s "$TMP/fix.json" ]] && python3 -c '
import json, re, sys
result = json.load(open(sys.argv[1]))[0]
# A surrogate without its pair is U+FFFD in the file Node writes.
output = re.sub("[\ud800-\udfff]", "\ufffd", result.get("output") or "")
sys.exit(0 if output == open(sys.argv[2], encoding="utf-8").read() else 1)
' "$TMP/fix.json" tests/fix/expected/cases.ts &&
	(cd tests/fix && python3 ../eslint_lines.py fixes < "$TMP/fix.json") | sort > "$TMP/ref.txt" &&
	sort tests/fix/expected.txt | diff -u "$TMP/ref.txt" - > "$TMP/diff.txt"; then
	echo "ok     fix: the fixed text and $(wc -l < "$TMP/ref.txt") remaining ESLint messages"
else
	echo "FAIL   tests/fix does not match eslint --fix"
	cat "$TMP/diff.txt" "$TMP/fix.err"
	fail=1
fi
# tests/config: ESLint reading eslint.config.mjs (ignores, rules per folder, linterOptions), from
# that directory.
(cd tests/config && node "../../$NM/eslint/bin/eslint.js" --config eslint.config.mjs --format json \
	$(find . -name '*.ts' | sed 's|^\./||' | sort)) > "$TMP/config.json" 2> "$TMP/config.err"
if [[ -s "$TMP/config.json" ]] && (cd tests/config && python3 ../eslint_lines.py fixes < "$TMP/config.json") | sort > "$TMP/ref.txt" &&
	sort tests/config/expected.txt | diff -u "$TMP/ref.txt" - > "$TMP/diff.txt"; then
	echo "ok     config: $(wc -l < "$TMP/ref.txt") ESLint messages"
else
	echo "FAIL   tests/config/expected.txt does not match ESLint"
	cat "$TMP/diff.txt" "$TMP/config.err"
	fail=1
fi
# tests/projects: the files in none of the projects typescript-eslint takes the types from, as
# ESLint reports them (its parsing error) in a single run (expected.txt) and in a run that is not
# one (expected-fix.txt, which tests/run.sh lints with --fix: --fix-dry-run with
# TSESTREE_SINGLE_RUN=false here), whose fixes give each file with `const` for `let`.
projects_files=(default-project/d-in.ts default-project/d-out.ts default-project/d-out2.ts default-project/in.ts
	default-project/out.ts project/a.ts project/b.ts
	service/.generated/g.d.ts service/a.ts service/b.ts service/c.ts service/nested/x.ts service/nested/y.ts
	service/solution/s.ts
	above/in/m.ts jsconfig/both/l.ts jsconfig/j.ts jsconfig/sub/k.ts moved/default-project/d-m.ts own/o-n.ts
	stars/v.ts twice/x.ts wide/w.ts)
for run in single fix; do
	expected=tests/projects/expected.txt
	mode=()
	if [[ $run == fix ]]; then
		expected=tests/projects/expected-fix.txt
		mode=(--fix-dry-run)
	fi
	(cd tests/projects && TSESTREE_SINGLE_RUN=$([[ $run == fix ]] && echo false || echo true) node "../../$NM/eslint/bin/eslint.js" \
		--config eslint.config.mjs --format json "${mode[@]}" "${projects_files[@]}") > "$TMP/projects.json" 2> "$TMP/projects.err"
	if [[ -s "$TMP/projects.json" ]] && (cd tests/projects && python3 ../eslint_lines.py fixes < "$TMP/projects.json") |
		sed "s|$PWD/tests/projects|<tests/projects>|g" | sort > "$TMP/ref.txt" &&
		sort "$expected" | diff -u "$TMP/ref.txt" - > "$TMP/diff.txt" &&
		python3 - "$TMP/projects.json" << 'PY'; then
import json, re, sys
for result in json.load(open(sys.argv[1])):
    if 'output' in result and result['output'] != re.sub(r'^let ', 'const ', open(result['filePath']).read(), flags=re.M):
        sys.exit(f"{result['filePath']}: ESLint's fixes give another text")
PY
		echo "ok     projects ($run run): $(wc -l < "$TMP/ref.txt") ESLint messages"
	else
		echo "FAIL   $expected does not match ESLint"
		cat "$TMP/diff.txt" "$TMP/projects.err"
		fail=1
	fi
done
# The print-config.json of two folders of tests/config is what `eslint --print-config` prints for
# their files, with <tests/config> in the place of the directory.
for folder in unused-inline neighbours; do
	if (cd tests/config && node "../../$NM/eslint/bin/eslint.js" --config eslint.config.mjs --print-config "$folder/a.ts") 2> "$TMP/print-config.err" |
		sed "s|$PWD/tests/config|<tests/config>|" | diff -u - "tests/config/$folder/print-config.json" > "$TMP/diff.txt"; then
		echo "ok     config: the output of --print-config for $folder"
	else
		echo "FAIL   tests/config/$folder/print-config.json is not what eslint --print-config prints"
		cat "$TMP/diff.txt" "$TMP/print-config.err"
		fail=1
	fi
done
# tests/config-errors: configurations ESLint does not take. The eslint command ends with code 2 and
# prints, for the rules of each JSON file, the text of the .txt next to it.
for json in tests/config-errors/*.json; do
	[[ $(basename "$json") == tsconfig.json ]] && continue
	code=0
	RULES=$(basename "$json") node "$NM/eslint/bin/eslint.js" --config tests/config-errors/eslint.config.mjs \
		tests/config-errors/cases.ts > /dev/null 2> "$TMP/config-error.err" || code=$?
	if [[ $code -eq 2 ]] && python3 tests/eslint_error.py < "$TMP/config-error.err" | diff -u - "${json%.json}.txt" > "$TMP/diff.txt"; then
		echo "ok     config-errors: $(basename "$json")"
	else
		echo "FAIL   ${json%.json}.txt is not what ESLint prints (code $code)"
		cat "$TMP/diff.txt"
		fail=1
	fi
done
# tests/rule-throws: rules that throw with options ESLint takes. The eslint command ends with code 2 and
# prints the text of the .txt next to each JSON, for the files cases.txt gives it.
while read -r name files; do
	code=0
	(cd tests/rule-throws && RULES="$name.json" node "../../$NM/eslint/bin/eslint.js" $files) > "$TMP/throws.out" 2> "$TMP/throws.err" || code=$?
	if [[ $code -eq 2 && ! -s "$TMP/throws.out" ]] &&
		python3 tests/eslint_error.py < "$TMP/throws.err" | sed "s|$PWD/tests/rule-throws|<root>|" | diff -u - "tests/rule-throws/$name.txt" > "$TMP/diff.txt"; then
		echo "ok     rule-throws: $name"
	else
		echo "FAIL   tests/rule-throws/$name.txt is not what ESLint prints (code $code)"
		cat "$TMP/diff.txt"
		fail=1
	fi
done < tests/rule-throws/cases.txt
# Any other message (parse errors, a rule in another rule's file) is a failure.
if grep -vP "^tests/rules/((?:svelte/@[^/]+/|@eslint-community/eslint-comments/|@[^/]+/|seyfert/|unicorn/|perfectionist/|marcrock/|promise/|regexp/|import-x/|react/|react-hooks/|jsx-a11y/|vue/|svelte/|css/)?[^/]+)/(?:.+/)?cases\.(?:tsx?|vue|svelte|css):[0-9]+:[0-9]+\t\1\t" "$TMP/reference.txt" > "$TMP/others.txt"; then
	echo "FAIL   unexpected ESLint messages:"
	cat "$TMP/others.txt"
	fail=1
fi
# typescript-eslint's own tests of the ported rules (tests/upstream/README.md): ESLint gives what
# each test expects, but the cases tests/upstream/known.txt lists for it, so the fixtures reproduce
# typescript-eslint's own run; and on every case veslint prints, line for line and in the same
# order, what ESLint gives, but the cases known.txt lists.
# Each plugin with its fixtures: typescript-eslint's (tests/upstream/setup.sh) and
# @slipher/eslint-plugin's (tests/upstream/seyfert/setup.sh).
upstream_tests() { # label setup plugin-directory
	local label=$1 setup=$2 dir=$3 rules group
	local fixtures="$TMP/upstream-$dir"
	if ! "$setup" "$fixtures" 2> "$TMP/upstream-setup.err"; then
		echo "FAIL   $label: $(cat "$TMP/upstream-setup.err")"
		fail=1
		return
	fi
	if [[ $dir == core ]]; then
		# ESLint core: tests/rules/<rule>/upstream.json, one level down.
		mapfile -t rules < <(find tests/rules -mindepth 2 -maxdepth 2 -name upstream.json | sed -E 's|^tests/rules/(.*)/upstream\.json$|\1|' | sort)
	else
		mapfile -t rules < <(find "tests/rules/$dir" -name upstream.json | sed -E 's|^tests/rules/(.*)/upstream\.json$|\1|' | sort)
	fi
	[[ ${#rules[@]} -gt 0 ]] || return 0
	# JOBS groups of rules, the rules dealt in turn (the big ones fall in different groups).
	local groups=$JOBS k index pids=() codes=0
	[[ $groups -le ${#rules[@]} ]] || groups=${#rules[@]}
	local -a group_of
	for ((k = 0; k < groups; k++)); do
		group_of[k]=''
		for index in "${!rules[@]}"; do
			[[ $((index % groups)) -eq $k ]] && group_of[k]+="${rules[index]}"$'\n'
		done
	done
	for ((k = 0; k < groups; k++)); do
		mapfile -t group <<< "${group_of[k]%$'\n'}"
		node tests/rules/upstream_eslint.mjs "$fixtures" "$TMP/upstream-eslint-$dir" "${group[@]}" > "$TMP/upstream-eslint.$k.out" 2>&1 &
		pids+=($!)
	done
	for k in "${!pids[@]}"; do
		wait "${pids[k]}" || codes=1
	done
	if [[ $codes -eq 0 ]]; then
		echo "ok     $label: ESLint gives what they expect in the ${#rules[@]} rules (known.txt aside)"
	else
		echo "FAIL   $label: ESLint does not give what they expect"
		for ((k = 0; k < groups; k++)); do
			grep -v '^ok' "$TMP/upstream-eslint.$k.out"
		done
		fail=1
	fi
	# Its own verdict is the one of tests/run.sh; here only its lines matter.
	pids=()
	for ((k = 0; k < groups; k++)); do
		mapfile -t group <<< "${group_of[k]%$'\n'}"
		python3 tests/upstream_check.py ./veslint "$fixtures" "$TMP/upstream-configs-$dir.$k" \
			--lines "$TMP/upstream-veslint-$dir.$k.txt" "${group[@]}" > /dev/null 2>&1 &
		pids+=($!)
	done
	for k in "${!pids[@]}"; do
		wait "${pids[k]}"
	done
	for ((k = 0; k < groups; k++)); do
		cat "$TMP/upstream-veslint-$dir.$k.txt"
	done > "$TMP/upstream-veslint-$dir.txt"
	if python3 tests/upstream_compare.py "$TMP/upstream-eslint-$dir" "$TMP/upstream-veslint-$dir.txt" "${rules[@]}" > "$TMP/upstream-compare.out"; then
		echo "ok     $label: $(tail -1 "$TMP/upstream-compare.out")"
	else
		echo "FAIL   $label: veslint does not print what ESLint gives"
		cat "$TMP/upstream-compare.out"
		fail=1
	fi
}
upstream_tests "upstream tests" tests/upstream/setup.sh @typescript-eslint
upstream_tests "@slipher/eslint-plugin's tests" tests/upstream/seyfert/setup.sh seyfert
# ESLint's own tests of its core rules, linted as TypeScript in typescript-eslint's fixtures.
upstream_tests "ESLint's tests" tests/upstream/setup.sh core
# eslint-plugin-unicorn's tests, the same way.
upstream_tests "eslint-plugin-unicorn's tests" tests/upstream/setup.sh unicorn
# @stylistic/eslint-plugin's tests, the same way.
upstream_tests "@stylistic/eslint-plugin's tests" tests/upstream/setup.sh @stylistic
# eslint-plugin-perfectionist's tests, the same way.
upstream_tests "eslint-plugin-perfectionist's tests" tests/upstream/setup.sh perfectionist
# The tests of @marcrock22/eslintcf's own rules (`marcrock/*`), the same way.
upstream_tests "@marcrock22/eslintcf's tests" tests/upstream/setup.sh marcrock
# The tests of @eslint-community/eslint-plugin-eslint-comments, the same way.
upstream_tests "@eslint-community/eslint-plugin-eslint-comments' tests" tests/upstream/setup.sh @eslint-community
# eslint-plugin-promise's tests, the same way.
upstream_tests "eslint-plugin-promise's tests" tests/upstream/setup.sh promise
# eslint-plugin-regexp's tests, the same way.
upstream_tests "eslint-plugin-regexp's tests" tests/upstream/setup.sh regexp
# eslint-plugin-import-x's tests, in their own fixtures.
upstream_tests "eslint-plugin-import-x's tests" tests/upstream/import-x/setup.sh import-x
# The tests of the React plugins (eslint-plugin-react, eslint-plugin-react-hooks and
# eslint-plugin-jsx-a11y), the same way.
upstream_tests "eslint-plugin-react's tests" tests/upstream/setup.sh react
upstream_tests "eslint-plugin-react-hooks' tests" tests/upstream/setup.sh react-hooks
upstream_tests "eslint-plugin-jsx-a11y's tests" tests/upstream/setup.sh jsx-a11y
# @eslint/css's tests, each case a file.css of an empty directory.
upstream_tests "@eslint/css's tests" mkdir css
# eslint-plugin-vue's tests of the vue/* rules veslint has (tests/upstream/README.md): ESLint gives
# what each test expects on tests/rules/vue/<rule>/upstream.json; the cases converted to TypeScript
# (upstream.ts.json) are what tests/rules/vue/upstream_ts.mjs makes of them now; and on every
# converted case veslint prints, line for line and in the same order, what ESLint gives.
mapfile -t vue_rules < <(find tests/rules/vue -name expected.txt | sed -E 's|^tests/rules/(.*)/expected\.txt$|\1|' | sort)
if [[ ${#vue_rules[@]} -gt 0 ]]; then
	if node tests/rules/vue/upstream_eslint.mjs "${vue_rules[@]}" > "$TMP/vue-upstream.out" 2>&1; then
		echo "ok     eslint-plugin-vue's tests: $(tail -1 "$TMP/vue-upstream.out")"
	else
		echo "FAIL   eslint-plugin-vue's tests: ESLint does not give what they expect"
		grep -v '^ok' "$TMP/vue-upstream.out"
		fail=1
	fi
	if node tests/rules/vue/upstream_ts.mjs --check --out "$TMP/vue-eslint" "${vue_rules[@]}" > "$TMP/vue-ts.out" 2>&1; then
		echo "ok     eslint-plugin-vue's tests as TypeScript: $(tail -1 "$TMP/vue-ts.out")"
	else
		echo "FAIL   eslint-plugin-vue's tests as TypeScript: upstream.ts.json is not what ESLint gives"
		grep -v '^vue/' "$TMP/vue-ts.out"
		fail=1
	fi
	if ! tests/upstream/vue/setup.sh "$TMP/upstream-vue" 2> "$TMP/upstream-vue-setup.err"; then
		echo "FAIL   eslint-plugin-vue's tests: $(cat "$TMP/upstream-vue-setup.err")"
		fail=1
	else
		python3 tests/upstream_check.py ./veslint "$TMP/upstream-vue" "$TMP/upstream-configs-vue" \
			--lines "$TMP/upstream-veslint-vue.txt" "${vue_rules[@]}" > /dev/null 2>&1
		if python3 tests/upstream_compare.py "$TMP/vue-eslint" "$TMP/upstream-veslint-vue.txt" "${vue_rules[@]}" > "$TMP/upstream-compare.out"; then
			echo "ok     eslint-plugin-vue's tests as TypeScript: $(tail -1 "$TMP/upstream-compare.out")"
		else
			echo "FAIL   eslint-plugin-vue's tests as TypeScript: veslint does not print what ESLint gives"
			cat "$TMP/upstream-compare.out"
			fail=1
		fi
	fi
fi
# eslint-plugin-svelte's tests of the svelte/* rules veslint has (tests/upstream/README.md): ESLint
# gives what each test expects on tests/rules/svelte/<rule>/upstream.json; the cases converted to
# TypeScript (upstream.ts.json) are what tests/rules/svelte/upstream_ts.mjs makes of them now; and on
# every converted case veslint prints, line for line and in the same order, what ESLint gives.
mapfile -t svelte_rules < <(find tests/rules/svelte -name expected.txt | sed -E 's|^tests/rules/(.*)/expected\.txt$|\1|' | sort)
if [[ ${#svelte_rules[@]} -gt 0 ]]; then
	if node tests/rules/svelte/upstream_eslint.mjs "${svelte_rules[@]}" > "$TMP/svelte-upstream.out" 2>&1; then
		echo "ok     eslint-plugin-svelte's tests: $(tail -1 "$TMP/svelte-upstream.out")"
	else
		echo "FAIL   eslint-plugin-svelte's tests: ESLint does not give what they expect"
		grep -v '^ok' "$TMP/svelte-upstream.out"
		fail=1
	fi
	if node tests/rules/svelte/upstream_ts.mjs --check --out "$TMP/svelte-eslint" "${svelte_rules[@]}" > "$TMP/svelte-ts.out" 2>&1; then
		echo "ok     eslint-plugin-svelte's tests as TypeScript: $(tail -1 "$TMP/svelte-ts.out")"
	else
		echo "FAIL   eslint-plugin-svelte's tests as TypeScript: upstream.ts.json is not what ESLint gives"
		grep -v '^svelte/' "$TMP/svelte-ts.out"
		fail=1
	fi
	python3 tests/upstream_check.py ./veslint build/upstream/svelte/packages/eslint-plugin-svelte/tests/fixtures/rules \
		"$TMP/upstream-configs-svelte" --lines "$TMP/upstream-veslint-svelte.txt" "${svelte_rules[@]}" > /dev/null 2>&1
	if python3 tests/upstream_compare.py "$TMP/svelte-eslint" "$TMP/upstream-veslint-svelte.txt" "${svelte_rules[@]}" > "$TMP/upstream-compare.out"; then
		echo "ok     eslint-plugin-svelte's tests as TypeScript: $(tail -1 "$TMP/upstream-compare.out")"
	else
		echo "FAIL   eslint-plugin-svelte's tests as TypeScript: veslint does not print what ESLint gives"
		cat "$TMP/upstream-compare.out"
		fail=1
	fi
fi

exit $fail
