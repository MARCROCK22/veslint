#!/usr/bin/env bash
# pin.sh: pins expected.txt, what ESLint 10.17.0 gives with the types of each project of this directory:
# .vue and .svelte files without imports and exports, whose names are global and the other files of the
# project see. Each line of runs.txt is a project and the files that are linted, in ESLint's order; each
# run is made with the project service (service.json) and with the programs of the tsconfig
# (project.json): `<project> <mode>: <line>`. The ones of the project `fix` are also made with --fix, on a
# copy: `fix <mode> --fix: <line>`, and the lines of the fixed files after them. When not all of
# the files of a project are linted, their names are after the mode.
# The section "globals" of tests/run.sh compares veslint with it (globals.sh).
set -uo pipefail
cd "$(dirname "$0")"
ROOT=$(cd ../../.. && pwd)
export ESLINT="$ROOT/build/eval/spider-byte/node_modules/eslint/bin/eslint.js"
lint() { # mode options files...
	local mode=$1
	shift
	# With one thread for the files, ESLint reads, and so lints, them in the order it is given.
	GLOBALS_CONFIG=$GLOBALS/$mode.json UV_THREADPOOL_SIZE=1 node "$ESLINT" --config "$GLOBALS/eslint.globals.config.mjs" --format json "$@" |
		python3 "$GLOBALS/../../eslint_lines.py" fixes
}
export -f lint
./globals.sh lint > expected.txt
wc -l < expected.txt
