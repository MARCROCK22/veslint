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
#   css-deps     build/upstream/css-deps: @eslint/css and css-tree
#   plugins-new  build/upstream/plugins-new: the plugins of eslint-comments, promise and regexp, the first
#                of which a configuration of tests/css-lint has
#
# These are the ones without arguments. tests/rules/reference.sh, tests/rules/cross.sh and the
# generators of tools/ need the rest too, which `all` installs with them:
#
#   perfectionist-deps, react-plugins
#                build/upstream/<name>: the other plugins
#   css-corpus   build/upstream/css-corpus: published stylesheets for tools/css_diff.mjs
#   clones       build/upstream/<name>: the sources and the tests of ESLint and of the plugins (the
#                table below; `clone:NAME` for one)
#
# One that is there already is left as it is: tests/run.sh skips what needs a missing one, and says so.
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

# The clones: name, repository, tag or commit, and the paths of a sparse checkout (all without them).
clones=(
	"typescript-eslint typescript-eslint/typescript-eslint v8.77.0 packages/eslint-plugin/src packages/eslint-plugin/tests packages/eslint-plugin/typings packages/rule-tester/src packages/type-utils/src packages/utils/src packages/scope-manager/src packages/typescript-estree/src"
	"eslint eslint/eslint v10.17.0 tests/lib/rules tests/lib/linter tests/_utils tests/fixtures lib conf"
	"unicorn sindresorhus/eslint-plugin-unicorn v81.0.2 test rules docs scripts"
	"stylistic eslint-stylistic/eslint-stylistic v6.1.1 packages/eslint-plugin shared"
	"perfectionist azat-io/eslint-plugin-perfectionist v5.14.0"
	"eslintcf MARCROCK22/eslintcf v0.0.3"
	"eslint-comments eslint-community/eslint-plugin-eslint-comments v4.8.1"
	"promise eslint-community/eslint-plugin-promise v7.3.0"
	"regexp ota-meshi/eslint-plugin-regexp v3.3.3"
	"react-plugin jsx-eslint/eslint-plugin-react v7.37.5"
	"jsx-a11y jsx-eslint/eslint-plugin-jsx-a11y v6.10.2"
	"react-repo facebook/react eslint-plugin-react-hooks@7.1.1 packages/eslint-plugin-react-hooks compiler"
	"vue vuejs/eslint-plugin-vue v10.14.0"
	"import-x-repo un-ts/eslint-plugin-import-x v4.20.4"
	"extra tiramisulabs/extra 221401c7c2 packages/eslint-plugin"
	"svelte-repo sveltejs/svelte svelte@5.63.0 packages/svelte"
	"svelte-eslint-parser sveltejs/svelte-eslint-parser v1.13.0"
	"vue-eslint-parser vuejs/vue-eslint-parser v10.5.1"
	"css eslint/css css-v2.0.1 src tests"
	"csstree eslint/csstree css-tree-v4.1.5 lib fixtures"
)

# clone NAME: one of the table, in build/upstream/NAME.
clone() {
	local row name repository ref paths
	for row in "${clones[@]}"; do
		read -r name repository ref paths <<< "$row"
		[[ $name == "$1" ]] || continue
		local dir=$root/build/upstream/$name
		if [[ -e $dir/.git ]]; then
			echo "$name: already in build/upstream/$name"
			return
		fi
		mkdir -p "$dir"
		git -C "$dir" init -q
		git -C "$dir" remote add origin "https://github.com/$repository"
		# shellcheck disable=SC2086 # the paths are words
		[[ -z $paths ]] || git -C "$dir" sparse-checkout set $paths
		if [[ $ref =~ ^[0-9a-f]{10}$ ]]; then
			# A short commit cannot be fetched: the history without its files.
			git -C "$dir" fetch -q --filter=blob:none origin
		else
			git -C "$dir" fetch -q --depth 1 --filter=blob:none origin "refs/tags/$ref:refs/tags/$ref"
		fi
		git -C "$dir" -c advice.detachedHead=false checkout -q "$ref"
		echo "$name: $ref in build/upstream/$name"
		return
	done
	echo "tests/oracles/setup.sh: unknown clone $1" >&2
	exit 2
}

# link TARGET LINK: LINK points to TARGET, in the place of what is there.
link() {
	rm -rf "$2"
	ln -s "$1" "$2"
}

all=(eval types seyfert vue-deps svelte-deps import-x svelte css-deps plugins-new perfectionist-deps react-plugins css-corpus clones)
[[ $# -gt 0 ]] || set -- "${all[@]:0:9}"
[[ $1 != all ]] || set -- "${all[@]}"
for name in "$@"; do
	case $name in
		eval) install eval "$root/build/eval/spider-byte" ;;
		types | vue-deps | svelte-deps | import-x | react-plugins | css-deps | css-corpus)
			install "$name" "$root/build/upstream/$name"
			;;
		seyfert | plugins-new | perfectionist-deps)
			install "$name" "$root/build/upstream/$name"
			# The ESLint and the TypeScript 6 of build/eval, where the plugins look for them (without a
			# link Node finds veslint's own TypeScript 7, which has no compiler API).
			nm=$root/build/upstream/$name/node_modules
			link ../../../eval/spider-byte/node_modules/typescript "$nm/typescript"
			[[ $name != seyfert ]] || link ../../../eval/spider-byte/node_modules/eslint "$nm/eslint"
			;;
		clones)
			for row in "${clones[@]}"; do
				clone "${row%% *}"
			done
			# The published build of eslint-plugin-vue is its clone's (its tests import it), and unicorn's
			# tests import outdent.
			if [[ ! -e $root/build/upstream/vue/dist ]]; then
				cp -r "$root/build/upstream/vue-deps/node_modules/eslint-plugin-vue/dist" "$root/build/upstream/vue/dist"
			fi
			install unicorn-deps "$root/build/upstream/unicorn-deps"
			;;
		clone:*) clone "${name#clone:}" ;;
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
