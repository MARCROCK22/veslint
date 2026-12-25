#!/usr/bin/env bash
# tools/lab.sh COMMANDS: runs commands on GitHub Actions with the files of this checkout as they are,
# committed or not, and brings back what they change. COMMANDS are lines of bash with the commands of
# tools/lab/run.sh, or `-` to read them from the standard input:
#
#   tools/lab.sh 'rule unicorn/no-new-array'
#   tools/lab.sh $'pin unicorn/no-new-array\nvtest rules/rules_test.v'
#
# It pushes a commit with the files to the branch labs/<this branch>, waits for its run of
# .github/workflows/lab.yml, prints its log, applies its changes here and deletes the branch. The
# commits of this branch are left alone. Nothing runs in this machine.
#
#   tools/lab.sh --wait RUN   the rest of the work of a run whose wait was interrupted
#
# The exit code is 0 when every command went well. LAB_NAME: another name for the branch. LAB_LINES:
# how many lines of the log to print (300). LAB_APPLY=0: leaves the changes of the run in its patch,
# for runs in parallel that change the same files.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
repository=$(git remote get-url origin | sed -E 's|^.*github\.com[:/]||; s|\.git$||')
name=${LAB_NAME:-$(git branch --show-current)}
branch=labs/${name//\//-}

if [[ ${1:-} == --wait ]]; then
	run=$2
else
	commands=${1:?commands}
	[[ $commands != - ]] || commands=$(cat)
	index=$(mktemp)
	trap 'rm -f "$index"' EXIT
	cp "$(git rev-parse --git-path index)" "$index"
	GIT_INDEX_FILE=$index git add -A
	tree=$(GIT_INDEX_FILE=$index git write-tree)
	base=$(git merge-base origin/main HEAD)
	files=$(git diff --name-only --diff-filter=d "$base" "$tree" -- '*.v' | sed 's/^/#v /')
	commit=$(printf 'lab: %s\n%s\n%s\n' "$name" "$files" "$commands" | git commit-tree "$tree" -p HEAD)
	# The branch is this script's own: a run still going there is of an older push.
	git push -q --force origin "$commit:refs/heads/$branch"
	run=''
	for _ in $(seq 40); do
		# By the commit, not by the workflow: GitHub finds a workflow by its file only when main has it.
		run=$(gh api "repos/$repository/actions/runs?head_sha=$commit" -q '[.workflow_runs[] | select(.name == "Lab")][0].id // empty' 2> /dev/null || true)
		[[ ! $run =~ ^[0-9]+$ ]] || break
		sleep 5
	done
	[[ $run =~ ^[0-9]+$ ]] || { echo "no run of lab.yml for $commit" >&2; exit 2; }
	echo "run $run: https://github.com/$repository/actions/runs/$run (tools/lab.sh --wait $run)"
fi

while [[ $(gh api "repos/$repository/actions/runs/$run" -q .status 2> /dev/null || true) != completed ]]; do
	sleep 30
done
conclusion=$(gh api "repos/$repository/actions/runs/$run" -q .conclusion)
# The log and the patch of the last run of the branch stay there.
result=${TMPDIR:-/tmp}/veslint-lab-${name//\//-}
# The files of the run before, whatever the commands left: the download does not write over one.
rm -f "${result:?}"/*
if gh run download "$run" -R "$repository" -n lab -D "$result" 2> /dev/null; then
	log=$result/log.txt
	lines=${LAB_LINES:-300}
	if [[ $(wc -l < "$log") -gt $lines ]]; then
		head -n $((lines / 5)) "$log"
		echo "… ($(wc -l < "$log") lines: $log)"
		tail -n $((lines * 4 / 5)) "$log"
	else
		cat "$log"
	fi
	if [[ -s $result/changes.patch && ${LAB_APPLY:-1} == 0 ]]; then
		echo "not applied here: $result/changes.patch"
	elif [[ -s $result/changes.patch ]]; then
		if git apply --whitespace=nowarn "$result/changes.patch"; then
			echo "applied here: $(git apply --numstat "$result/changes.patch" | wc -l) files"
		else
			echo "the changes of the run do not apply here: $result/changes.patch" >&2
			conclusion=conflict
		fi
	fi
else
	echo "the run gave no results ($conclusion):"
	gh run view "$run" -R "$repository" --log-failed 2> /dev/null | tail -60 || true
fi
git push -q origin --delete "$branch" 2> /dev/null || true
[[ $conclusion == success ]]
