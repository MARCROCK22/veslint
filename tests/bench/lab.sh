#!/usr/bin/env bash
# tests/bench/lab.sh VERSION [PROJECT...]: tests/bench/run.sh with the binary of a release (0.54.0), in
# GitHub Actions (tools/lab.sh): a machine for each project, all at once, so nothing else runs where a
# tool is timed. It writes docs/bench/results.json and, with tools/bench_chart.mjs, the charts and the
# table of the README. RUNS: hyperfine's runs (10).
set -euo pipefail
cd "$(dirname "$0")/../.."
version=${1:?version}
shift
[[ $# -gt 0 ]] || set -- zod recharts typescript stylesheets
hyperfine=https://github.com/sharkdp/hyperfine/releases/download/v2.0.0/hyperfine-v2.0.0-x86_64-unknown-linux-gnu.tar.gz
veslint=https://github.com/MARCROCK22/veslint/releases/download/v$version/veslint-$version-linux-x64.tar.gz
logs=$(mktemp -d)
pids=()
for project in "$@"; do
	LAB_NAME=bench-$project LAB_APPLY=0 tools/lab.sh "
tools=\$(mktemp -d)
mkdir \"\$tools/hyperfine\" \"\$tools/veslint\" build/bench
curl -sfL $hyperfine | tar xz -C \"\$tools/hyperfine\" --strip-components=1
curl -sfL $veslint | tar xz -C \"\$tools/veslint\" --strip-components=1
export PATH=\$tools/hyperfine:\$PATH VESLINT=\$tools/veslint/veslint RUNS=${RUNS:-10}
cp tests/bench/package.json tests/bench/package-lock.json build/bench/
(cd build/bench && npm ci --no-audit --no-fund)
node tools/bench_rules.mjs
step $project tests/bench/run.sh $project
cp build/bench/results.json docs/bench/$project.json" > "$logs/$project" 2>&1 &
	pids+=($!)
done
code=0
for pid in "${pids[@]}"; do wait "$pid" || code=1; done
parts=()
for project in "$@"; do
	if ! grep -q '^LAB OK' "$logs/$project"; then
		echo "FAIL   $project: $logs/$project"
		tail -20 "$logs/$project"
		continue
	fi
	patch=${TMPDIR:-/tmp}/veslint-lab-bench-$project/changes.patch
	git apply --include="docs/bench/$project.json" "$patch"
	# Every machine makes the same list of rules.
	if [[ ${#parts[@]} -eq 0 ]] && grep -q '^+++ b/tests/bench/syntactic-rules.json' "$patch"; then
		git apply --include=tests/bench/syntactic-rules.json "$patch"
	fi
	parts+=("docs/bench/$project.json")
done
[[ $code -eq 0 ]] || exit 1
node tools/bench_chart.mjs "${parts[@]}"
rm "${parts[@]}"
