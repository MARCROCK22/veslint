#!/usr/bin/env bash
# pin.sh: pins what ESLint 10.17.0 + @eslint/css 2.0.1 give for the projects of tests/css-lint, which
# check.py compares veslint with:
#   - <project>/expected.txt: ESLint's problems for `eslint .` in it, as `veslint --fixes` lines;
#   - names.txt: the same for the files given by name in names.args, where a file that ESLint does not
#     lint has its warning;
#   - fix/fixed: the files of fix/ after `eslint --fix .`, and in expected.txt what is left.
# Run it after changing them, and check the differences: veslint must give the same. It needs
# build/upstream/css-deps and build/eval (tests/oracles/setup.sh).
set -uo pipefail
cd "$(dirname "$0")"
DIR=$(pwd)
ROOT=$(cd ../.. && pwd)
ESLINT=$ROOT/build/upstream/css-deps/node_modules/eslint/bin/eslint.js
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
failed=0
# eslint_lines ARGS...: ESLint's lines in the current directory, the files in the order of their paths.
eslint_lines() {
	node "$ESLINT" --format json "$@" > "$TMP/eslint.json" 2> "$TMP/eslint.err"
	if [[ ! -s $TMP/eslint.json ]]; then
		echo "ESLint gives no results in $(pwd):" >&2
		head -20 "$TMP/eslint.err" >&2
		failed=1
		return
	fi
	python3 "$ROOT/tests/eslint_lines.py" fixes < "$TMP/eslint.json" | LC_ALL=C sort -s -t: -k1,1
}
for project in issue languages nested directives errors options json; do
	(cd "$project" && eslint_lines .) > "$TMP/lines"
	mv "$TMP/lines" "$project/expected.txt"
	echo "$project: $(wc -l < "$project/expected.txt") lines"
done
: > names.txt
while read -r project files; do
	# shellcheck disable=SC2086 # the names are words
	(cd "$project" && eslint_lines --config eslint.config.mjs $files | sed "s|^|$project: |") >> names.txt
done < names.args
echo "names: $(wc -l < names.txt) lines"
mkdir -p fix/fixed "$TMP/fix"
cp fix/*.css "$TMP/fix/"
(cd "$TMP/fix" && eslint_lines --config "$DIR/fix/eslint.config.mjs" --fix .) > fix/fixed/expected.txt
cp "$TMP"/fix/*.css fix/fixed/
echo "fix: $(wc -l < fix/fixed/expected.txt) lines"
exit $failed
