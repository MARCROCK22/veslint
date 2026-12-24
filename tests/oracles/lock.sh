#!/usr/bin/env bash
# tests/oracles/lock.sh [NAME...]: writes again the package-lock.json of the directories here (all of
# them without arguments) from their package.json, after a change of a version there.
set -euo pipefail
cd "$(dirname "$0")"
[[ $# -gt 0 ]] || set -- */
for name in "$@"; do
	(cd "$name" && rm -f package-lock.json &&
		npm install --package-lock-only --ignore-scripts --legacy-peer-deps --no-audit --no-fund --loglevel=error)
	echo "${name%/}: locked"
done
