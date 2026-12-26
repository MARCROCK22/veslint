#!/usr/bin/env bash
# pin.sh: pins expected.txt, what ESLint 10.17.0 + vue-eslint-parser 10.5.1 + typescript-eslint
# 8.77.0 give for the .vue files of this directory with each JSON configuration (its rules and the
# vueFeatures and the templateTokenizer of its parserOptions): one `<config>: <line>` per problem, as
# `veslint --config <config>.json --fixes` prints it. The "Vue files" section of tests/run.sh compares
# veslint with it.
set -uo pipefail
cd "$(dirname "$0")"
ROOT=$(cd ../../.. && pwd)
for config in css-off directives falsy filter-off interpolation-off jsx jsx-no-program lines macros none pug pug-text; do
	files=(filters.vue interpolation.vue jsx.vue jsx-both.vue macros.vue pug.vue pug-error.vue style.vue)
	# A rule that reports before vue/comment-directive, at the place of its first comment.
	[[ $config != directives ]] || files=(disabled_first.vue)
	# Lines the parser counts otherwise than `sourceCode.lines` (U+2028).
	[[ $config != lines ]] || files=(lines-directives.vue lines-jsx.vue)
	# Text blocks, on which vue/html-indent of ESLint crashes.
	[[ $config != pug-text ]] || files=(pug-text.vue pug-crash.vue)
	FEATURES_CONFIG=$config.json node "$ROOT/build/eval/spider-byte/node_modules/eslint/bin/eslint.js" \
		--config eslint.features.config.mjs --format json "${files[@]}" |
		python3 "$ROOT/tests/eslint_lines.py" fixes | sed "s|^$PWD/||; s|^|$config: |"
done | LC_ALL=C sort > expected.txt
wc -l < expected.txt
