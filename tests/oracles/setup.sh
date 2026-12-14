#!/usr/bin/env bash
# tests/oracles/setup.sh [NAME...]: installs under build/ what tests/run.sh checks veslint with and a
# clone of the repository does not have, at pinned versions (the package-lock.json of each directory
# here), without running any install script:
#
#   eval         build/eval/spider-byte: ESLint, TypeScript 6 and typescript-eslint, which resolve the
#                configurations of the tests
#   types        build/upstream/types: @types/node and @types/react, for the plugins' own tests
#   seyfert      build/upstream/seyfert: seyfert and @slipher/eslint-plugin
#   vue-deps     build/upstream/vue-deps: vue and vue-eslint-parser
#   svelte-deps  build/upstream/svelte-deps: svelte and svelte-eslint-parser
#   import-x     build/upstream/import-x: eslint-plugin-import-x and its resolvers, which the cases of
#                its tests find in their node_modules
#   svelte       build/upstream/svelte: a clone of eslint-plugin-svelte, whose fixtures are its tests
#
# All of them without arguments. One that is there already is left as it is: tests/run.sh skips what
# needs a missing one, and says so. The ones that tests/rules/reference.sh needs besides are in
# tests/upstream/README.md.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)

# install NAME DIRECTORY: `npm ci` of tests/oracles/NAME in DIRECTORY.
install() {
	if [[ -d $2/node_modules ]]; then
		echo "$1: already in ${2#"$root"/}"
		return
	fi
	mkdir -p "$2"
	cp "$here/$1/package.json" "$here/$1/package-lock.json" "$2/"
	(cd "$2" && npm ci --ignore-scripts --legacy-peer-deps --no-audit --no-fund --loglevel=error)
	echo "$1: installed in ${2#"$root"/}"
}

[[ $# -gt 0 ]] || set -- eval types seyfert vue-deps svelte-deps import-x svelte
for name in "$@"; do
	case $name in
		eval) install eval "$root/build/eval/spider-byte" ;;
		types | seyfert | vue-deps | svelte-deps | import-x) install "$name" "$root/build/upstream/$name" ;;
		svelte)
			clone=$root/build/upstream/svelte
			if [[ -d $clone ]]; then
				echo "svelte: already in build/upstream/svelte"
			else
				git -c advice.detachedHead=false clone -q --depth 1 --branch eslint-plugin-svelte@3.24.1 \
					https://github.com/sveltejs/eslint-plugin-svelte "$clone"
				echo "svelte: cloned in build/upstream/svelte"
			fi
			# What its fixtures import.
			if [[ ! -e $clone/packages/eslint-plugin-svelte/node_modules ]]; then
				ln -s "$root/build/upstream/svelte-deps/node_modules" "$clone/packages/eslint-plugin-svelte/node_modules"
			fi
			;;
		*)
			echo "tests/oracles/setup.sh: unknown name $name" >&2
			exit 2
			;;
	esac
done
