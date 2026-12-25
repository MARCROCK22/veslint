#!/usr/bin/env bash
# Runs the ported rules together, with their default options, on every fixture of tests/rules, with
# ESLint 10.17.0 + typescript-eslint 8.77.0 (and @slipher/eslint-plugin 1.1.0 for the `seyfert/*`
# rules) and with veslint, and compares the findings (position, rule, messageId, message, fix,
# suggestions and end).
# reference.sh only runs each rule on its own fixtures; this also tells what a rule reports on the
# code written for the others. ESLint lints each file on its own (cross_eslint.mjs), since a rule that
# throws stops a whole run: such a file is compared without that rule, and one ESLint cannot parse is
# not compared. The differences must be the ones of cross.known.txt, which internals.md explains. Like
# reference.sh, it is outside `make test` and needs the dependencies tests/eval_spider_byte.sh
# installs and build/upstream/seyfert (tests/rules/seyfert/setup.sh).
#
# CROSS_PART=K/N compares only the K-th of N parts of the fixtures (whole rule directories), for
# several machines at the same time; veslint lints them all in every part, as one program.
# CROSS_ONLY=REGEX: only the fixtures whose path has it, for a few of them after a change.
# CROSS_RULES=REGEX: only the rules whose name has it, on all the fixtures: a few minutes for new ones.
# CROSS_DIFF=FILE: the differences are written there too, the lines cross.known.txt is made of.
set -uo pipefail
cd "$(dirname "$0")/../.."
if [[ ! -d build/eval/spider-byte/node_modules/typescript-eslint ]]; then
	echo "missing build/eval/spider-byte/node_modules: run tests/eval_spider_byte.sh first" >&2
	exit 2
fi
tests/rules/seyfert/setup.sh || exit 2
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
mapfile -t cases < <(find tests/rules -name cases.ts -o -name cases.tsx -o -name cases.vue -o -name cases.svelte -o -name cases.css | grep -E "${CROSS_ONLY:-.}" | sort)
python3 - > "$TMP/rules.json" <<'PY'
import json, os, re
# The directory of a rule is the one with an expected.txt, and its path is the rule's id.
rules = sorted(os.path.relpath(d, 'tests/rules') for d, _, files in os.walk('tests/rules') if 'expected.txt' in files)
rules = [r for r in rules if re.search(os.environ.get('CROSS_RULES', ''), r)]
required = json.load(open('tests/rules/required_options.json', encoding='utf-8'))
print(json.dumps({'rules': {r: ['error', *required[r]] if r in required else 'error' for r in rules}}))
PY
# When none of the rules is for CSS (one with a fixture of it is), the stylesheets are not linted.
if ! python3 - "$TMP/rules.json" <<'PY'; then
import json, os, sys
rules = json.load(open(sys.argv[1], encoding='utf-8'))['rules']
sys.exit(not any('cases.css' in files for r in rules for _, _, files in os.walk(f'tests/rules/{r}')))
PY
	mapfile -t cases < <(printf '%s\n' "${cases[@]}" | grep -v '/cases\.css$')
fi
# ESLint's lines of a rule directory are kept in build/eslint-cache/cross under the key of its files,
# the rules that run (rules.json), this configuration and the versions of ESLint and its plugins
# (tests/rules/eslint_cache.mjs): ESLint lints only the cases of the directories without them.
CROSS_CACHE=build/eslint-cache/cross-fixes
all_cases=("${cases[@]}")
node tests/rules/eslint_cache.mjs plan "$TMP/rules.json" tests/rules/eslint.cross.config.mjs tests/rules/cross_eslint.mjs \
	tests/eslint_lines.py tests/rules/eslint_cache.mjs -- "${all_cases[@]}" > "$TMP/plan.tsv" || exit 2
CROSS_PART=${CROSS_PART:-1/1}
if [[ ! $CROSS_PART =~ ^([1-9][0-9]*)/([1-9][0-9]*)$ || ${BASH_REMATCH[1]} -gt ${BASH_REMATCH[2]} ]]; then
	echo "CROSS_PART is K/N, the K-th of N parts, not '$CROSS_PART'" >&2
	exit 2
fi
part=$((BASH_REMATCH[1] - 1)) parts=${BASH_REMATCH[2]}
cases=()
: > "$TMP/eslint.cached"
: > "$TMP/plan.linted"
: > "$TMP/part.txt"
declare -A cached_dir=() part_of=()
position=0
while IFS=$'\t' read -r file dir key; do
	# A directory is of the part its first file falls in.
	[[ -n ${part_of[${dir:-$file}]:-} ]] || part_of[${dir:-$file}]=$((position * parts / ${#all_cases[@]}))
	position=$((position + 1))
	[[ ${part_of[${dir:-$file}]} -eq $part ]] || continue
	echo "$file" >> "$TMP/part.txt"
	if [[ -n $key && -n ${cached_dir[$dir]:-} ]]; then
		continue
	elif [[ -n $key && -f $CROSS_CACHE/$key.txt ]]; then
		cached_dir[$dir]=1
		cat "$CROSS_CACHE/$key.txt" >> "$TMP/eslint.cached"
	else
		cases+=("$file")
		printf '%s\t%s\t%s\n' "$file" "$dir" "$key" >> "$TMP/plan.linted"
	fi
done < "$TMP/plan.tsv"
echo "ESLint lints ${#cases[@]} of the $(wc -l < "$TMP/part.txt") fixtures of part $CROSS_PART (the others: $CROSS_CACHE)"
# veslint goes first: it takes a fraction of ESLint's time.
./veslint --fixes --config "$TMP/rules.json" "${all_cases[@]}" 2> "$TMP/veslint.err" > "$TMP/veslint.out"
code=$?
if [[ $code -gt 1 ]] || grep -q '^V panic\|^veslint: ' "$TMP/veslint.err"; then
	echo "FAIL   veslint ends with the code $code on all the fixtures, after $(tail -n 1 "$TMP/veslint.out" | cut -f1,2)"
	tail -n 40 "$TMP/veslint.err"
	exit 1
fi
python3 tests/own_paths.py < "$TMP/veslint.out" | sort > "$TMP/veslint.txt"
# ESLint in JOBS processes at a time (the CPUs by default), each on a group of consecutive files
# (the fixtures of a rule, with their tsconfig.json, stay together).
JOBS=${JOBS:-$(nproc 2> /dev/null || echo 2)}
[[ $JOBS -ge 1 ]] || JOBS=1
# A group has at most CROSS_GROUP_SIZE files: with the project service, typescript-eslint 8.77 keeps
# a program for each fixture directory (about 45 MB each), and ESLint's heap is 2 GB.
CROSS_GROUP_SIZE=${CROSS_GROUP_SIZE:-15}
size=$(((${#cases[@]} + JOBS - 1) / JOBS))
[[ $size -le $CROSS_GROUP_SIZE ]] || size=$CROSS_GROUP_SIZE
pids=()
for ((k = 0; k * size < ${#cases[@]}; k++)); do
	while [[ $(jobs -rp | wc -l) -ge $JOBS ]]; do
		wait -n
	done
	node tests/rules/cross_eslint.mjs tests/rules/eslint.cross.config.mjs "${cases[@]:k*size:size}" \
		> "$TMP/eslint.$k.json" 2> "$TMP/eslint.$k.err" &
	pids+=($!)
done
wait
for k in "${!pids[@]}"; do
	if [[ ! -s "$TMP/eslint.$k.json" ]]; then
		echo "FAIL   ESLint produced no results"
		cat "$TMP/eslint.$k.err"
		exit 1
	fi
done
for k in "${!pids[@]}"; do
	python3 tests/eslint_lines.py fixes < "$TMP/eslint.$k.json" || { touch "$TMP/eslint.bad"; break; }
done | python3 tests/own_paths.py > "$TMP/eslint.linted"
if [[ -f "$TMP/eslint.bad" ]]; then
	echo "FAIL   ESLint's results are not JSON"
	exit 1
fi
node tests/rules/eslint_cache.mjs store "$CROSS_CACHE" .txt "$TMP/eslint.linted" "$TMP/plan.linted" || exit 2
sort "$TMP/eslint.cached" "$TMP/eslint.linted" > "$TMP/eslint.txt"
python3 - "$TMP" <<'PY'
import collections, os, re, sys
tmp = sys.argv[1]
def read(name):
    out = []
    for line in open(f'{tmp}/{name}', encoding='utf-8', errors='replace', newline='\n').read().split('\n'):
        parts = line.split('\t')
        if len(parts) >= 4:
            # Position, rule, messageId, message, then what `--fixes` adds, and `warning` for one of severity 1.
            out.append(tuple(parts))
    return out
def path_of(finding):
    return finding[0].rsplit(':', 2)[0]
part = set(open(f'{tmp}/part.txt', encoding='utf-8').read().splitlines())
eslint, veslint = read('eslint.txt'), [f for f in read('veslint.txt') if path_of(f) in part]
is_run = re.compile(os.environ.get('CROSS_RULES', '')).search
with open(f'{tmp}/known.txt', 'w', encoding='utf-8') as out:
    for line in open('tests/rules/cross.known.txt', encoding='utf-8'):
        # A line with `#` says why the ones after it are there.
        if line.startswith('#'):
            continue
        kind, place, rules = line.split('\t')[:3]
        if kind == 'not compared' and rules not in ('eslint', 'crash'):
            run = ', '.join(rule for rule in rules.split(', ') if is_run(rule))
            line = line.replace(f'\t{rules}\t', f'\t{run}\t', 1)
        else:
            run = rules in ('eslint', 'crash') or is_run(rules)
        if run and (place if kind == 'not compared' else place.rsplit(':', 2)[0]) in part:
            out.write(line)
skipped = {path_of(f): f for f in eslint if f[1] in ('eslint', 'crash') and f[2] == 'fatal'}
# A rule that threw on a file (its message says which): the file is compared without it.
crashed = {(path_of(f), f[3].split(': ', 1)[0]): f for f in eslint if f[1:3] == ('crash', 'crash')}
eslint = [f for f in eslint if path_of(f) not in skipped and f[1] != 'crash']
veslint = [f for f in veslint if path_of(f) not in skipped and (path_of(f), f[1]) not in crashed]
e, v = collections.Counter(eslint), collections.Counter(veslint)
with open(f'{tmp}/diff.txt', 'w') as out:
    for path in sorted(skipped):
        out.write(f'not compared\t{path}\t{skipped[path][1]}\t{skipped[path][3]}\n')
    thrown = collections.defaultdict(list)
    for path, rule in sorted(crashed):
        thrown[path, crashed[path, rule][3].split(': ', 1)[1]].append(rule)
    for (path, message), rules in thrown.items():
        out.write(f'not compared\t{path}\t{", ".join(rules)}\t{message}\n')
    for f in sorted((e - v).elements()):
        out.write('only eslint\t' + '\t'.join(f) + '\n')
    for f in sorted((v - e).elements()):
        out.write('only veslint\t' + '\t'.join(f) + '\n')
print(f'{len(eslint)} ESLint findings, {len(veslint)} of veslint, {sum((e & v).values())} identical, in {len({path_of(f) for f in eslint + veslint})} files')
PY
[[ -z ${CROSS_DIFF:-} ]] || cp "$TMP/diff.txt" "$CROSS_DIFF"
if diff -u <(LC_ALL=C sort "$TMP/known.txt") <(LC_ALL=C sort "$TMP/diff.txt") > "$TMP/known.diff"; then
	echo "ok     every rule on every fixture: $(wc -l < "$TMP/known.txt") known differences"
else
	echo "FAIL   the differences are not those of tests/rules/cross.known.txt"
	cat "$TMP/known.diff"
	exit 1
fi
