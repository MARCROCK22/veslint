#!/usr/bin/env bash
# globals.sh COMMAND: what COMMAND MODE [--fix] FILE... prints for the runs of runs.txt, as expected.txt has
# it (pin.sh). COMMAND may be a function of the shell that calls it.
set -uo pipefail
cd "$(dirname "$0")"
GLOBALS=$(pwd)
export GLOBALS
tmp=$(mktemp -d)
one() { # number mode project files...
	local number=$1 mode=$2 project=$3 all
	shift 3
	all=$(cd "$project" && find src -type f -not -name '*.d.ts' -not -name '[NM].*' | wc -l)
	local name="$project $mode"
	[[ $# -eq $all ]] || name="$name $*"
	(cd "$project" && "$COMMAND" "$mode" "$@") | LC_ALL=C sort | sed "s|^|$name: |" > "$tmp/$number.$mode"
	if [[ $project == fix ]]; then
		cp -r fix "$tmp/fix.$number.$mode"
		(cd "$tmp/fix.$number.$mode" && "$COMMAND" "$mode" --fix "$@" | LC_ALL=C sort && grep -Hn '' src/*) |
			sed "s|^|$name --fix: |" >> "$tmp/$number.$mode"
	fi
}
COMMAND=$1
export COMMAND tmp
export -f one
number=100
while read -r project files; do
	number=$((number + 1))
	for mode in project service; do
		printf '%s\n' "$number $mode $project $files"
	done
done < runs.txt | xargs -P "${JOBS:-4}" -I{} bash -c 'one {}'
cat "$tmp"/[0-9]*
rm -r "$tmp"
