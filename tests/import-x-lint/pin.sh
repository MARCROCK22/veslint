#!/usr/bin/env bash
# pin.sh: pins what ESLint 10.17.0 + eslint-plugin-import-x 4.20.4 give for the project of
# tests/import-x-lint/project (modules in TypeScript, Vue and Svelte that import each other) with
# the rules and the settings of config.json, as `veslint --fixes` lines: expected.txt, which the
# "import-x on a project" section of tests/run.sh compares veslint with. Run it after changing the
# project or config.json, and check the differences: veslint must give the same (`<root>` is the
# directory of the project). It needs build/eval/spider-byte/node_modules, build/upstream/import-x,
# build/upstream/vue-deps and build/upstream/svelte-deps (tests/upstream/README.md).
set -euo pipefail
cd "$(dirname "$0")"
DIR=$(pwd)
ROOT=$(cd ../.. && pwd)
cd project
code=0
node "$ROOT/build/eval/spider-byte/node_modules/eslint/bin/eslint.js" --config "$DIR/eslint.import-x.config.mjs" \
	--format json outside src > "$DIR/eslint.json" || code=$?
[[ $code -le 1 ]] || { rm -f "$DIR/eslint.json"; exit "$code"; }
python3 "$ROOT/tests/eslint_lines.py" fixes < "$DIR/eslint.json" | python3 "$DIR/rooted.py" . | LC_ALL=C sort > "$DIR/expected.txt"
rm "$DIR/eslint.json"
echo "$(wc -l < "$DIR/expected.txt") problems"
