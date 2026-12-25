#!/usr/bin/env bash
# pin.sh: pins expected.txt, what ESLint 10.17.0 + eslint-plugin-svelte 3.24.1 give for the .svelte files
# of this directory with each JSON configuration: a <style lang="postcss"> goes through PostCSS with the
# configuration postcss-load-config finds, which here has no plugins (postcss.config.cjs), or one that is
# not installed (plugins/). One `<config>: <line>` per problem, as `veslint --config <config>.json --fixes`
# prints it; tests/run.sh compares veslint with it.
set -uo pipefail
cd "$(dirname "$0")"
ROOT=$(cd ../../.. && pwd)
for config in file none off plugins; do
	POSTCSS_CONFIG=$config.json node "$ROOT/build/eval/spider-byte/node_modules/eslint/bin/eslint.js" \
		--config eslint.postcss.config.mjs --format json ./*.svelte |
		python3 "$ROOT/tests/eslint_lines.py" fixes | sed "s|^$PWD/||; s|^|$config: |"
done | LC_ALL=C sort > expected.tmp
mv expected.tmp expected.txt
wc -l < expected.txt
