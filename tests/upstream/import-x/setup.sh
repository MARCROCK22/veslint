#!/usr/bin/env bash
# tests/upstream/import-x/setup.sh DIR: makes DIR, a directory that must not exist yet, what the
# tests of eslint-plugin-import-x 4.20.1 lint in. DIR/repo stands for the root of its repository, the
# directory the tests run in: its package.json, test/fixtures (tests/upstream/import-x/fixtures) and
# the packages of its node_modules the cases resolve (the links package.json declares, the plugin and
# its resolvers from build/upstream/import-x, typescript-eslint's parser, and an empty package for the
# others). DIR/tmp has the trees with symbolic links two of its test files make in a temporary
# directory. Exits with 2, naming what is missing, when one of the packages is not there.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/../../.." && pwd)
PACKAGES=$ROOT/build/upstream/import-x/node_modules
for package in eslint-plugin-import-x eslint-import-resolver-node eslint-import-resolver-typescript; do
	if [[ ! -e $PACKAGES/$package ]]; then
		echo "missing $PACKAGES/$package: see tests/upstream/README.md" >&2
		exit 2
	fi
done
if [[ -e $1 ]]; then
	echo "$1 exists already" >&2
	exit 1
fi
mkdir -p "$1"
DIR=$(cd "$1" && pwd)
# The project veslint lints every case with: the rules ask TypeScript nothing.
echo '{"compilerOptions": {"allowJs": true, "noEmit": true, "noResolve": true}, "files": []}' > "$DIR/tsconfig.json"
mkdir -p "$DIR/repo/test" "$DIR/repo/node_modules/@eslint" "$DIR/repo/node_modules/@test-scope" "$DIR/tmp"
cp "$ROOT/tests/upstream/import-x/package.json" "$DIR/repo/"
cp -r "$ROOT/tests/upstream/import-x/fixtures" "$DIR/repo/test/"
cd "$DIR/repo/node_modules"
for package in eslint-plugin-import-x eslint-import-resolver-node eslint-import-resolver-typescript typescript eslint debug; do
	ln -s "$(readlink -f "$PACKAGES/$package")" "$package"
done
# The parser `import-x/parsers` names, which is that of the other tests.
mkdir @typescript-eslint
ln -s "$(readlink -f "$ROOT/build/eval/spider-byte/node_modules/@typescript-eslint/parser")" @typescript-eslint/parser
ln -s ../../test/fixtures/order-redirect-scoped @eslint/import-test-order-redirect-scoped
ln -s ../../test/fixtures/symlinked-module @test-scope/some-module
ln -s ../test/fixtures/order-redirect eslint-import-test-order-redirect

file() {
	mkdir -p "$(dirname "$1")"
	printf '%s' "${2-}" > "$1"
}
for package in glob jest lodash; do
	file "$package/package.json" "{\"name\": \"$package\", \"main\": \"index.js\"}"
	file "$package/index.js"
done
# The file of the repository `..` is from test/fixtures.
file ../test/index.js
# The declaration file test/rules/no-duplicates.spec.ts gives several modules of svelte.
file ../test/fixtures/node_modules/svelte/types/index.d.ts
# test/rules/no-relative-packages.spec.ts: a workspace that reaches its packages through links.
mkdir "$DIR/tmp/no-relative-packages"
cd "$DIR/tmp/no-relative-packages"
file repo/packages/foo/package.json '{ "name": "foo" }'
file repo/packages/foo/index.js
file repo/packages/foo/src/deep/index.js
file store/shared/package.json '{ "name": "shared" }'
file store/shared/lib/util.js
file store/shared/lib/types.d.ts
file store/ts-shared/package.json '{ "name": "ts-shared" }'
file store/ts-shared/lib/util.ts
file store/mixed-shared/package.json '{ "name": "mixed-shared" }'
file store/mixed-shared/lib/util.ts
file store/mixed-shared-js/package.json '{ "name": "mixed-shared" }'
file store/mixed-shared-js/lib/util.js
file store/bootstrap/package.json '{ "name": "bootstrap" }'
file store/bootstrap/dist/css/bootstrap.css
file store/same-name/package.json '{ "name": "same-name" }'
file store/same-name/lib/index.js
file repo/packages/same-name/package.json '{ "name": "same-name" }'
mkdir repo/packages/foo/node_modules
ln -s ../../store/shared repo/packages/shared
ln -s ../../../../store/bootstrap repo/packages/foo/node_modules/bootstrap
ln -s ../../../../store/same-name repo/packages/foo/node_modules/same-name
ln -s ../../../../store/shared repo/packages/foo/node_modules/shared
ln -s ../../../../store/ts-shared repo/packages/foo/node_modules/ts-shared
ln -s ../../../../store/mixed-shared-js repo/packages/foo/node_modules/mixed-shared
ln -s ../../../store/shared/lib/util.js repo/packages/foo/linked.js
ln -s ../../../store/ts-shared/lib/util.ts repo/packages/foo/linked-ts.js
ln -s ../../../store/mixed-shared/lib/util.ts repo/packages/foo/linked-ts-conflict.js
ln -s ../../../store/shared/lib/types.d.ts repo/packages/foo/linked-dts.js
ln -s ../../../store/same-name/lib/index.js repo/packages/same-name/index.js
# test/rules/no-relative-parent-imports.spec.ts: a package reached through a link, and a package.json
# that is one.
mkdir "$DIR/tmp/no-relative-parent-imports"
cd "$DIR/tmp/no-relative-parent-imports"
file real/package.json '{}'
file real/lib/foo.js
mkdir real/src
ln -s real link
file shared/package.json '{}'
file shared/src/lib/foo.js
file shared/apps/x/src/lib/foo.js
ln -s ../../package.json shared/apps/x/package.json
