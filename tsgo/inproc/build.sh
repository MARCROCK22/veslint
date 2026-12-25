#!/usr/bin/env bash
# build.sh builds tsgo/inproc/out/libveslint_tsgo.a: TypeScript's API session as a C archive that
# veslint links (tsgo/inproc.c.v). It compiles the Go module `tsc` of the TypeScript checkout at the
# commit of the npm package veslint uses, with this directory's files added by `-overlay`
# (api_inprocess.go, api_fastjson.go and api_rules.go into internal/api, checker_types.go into
# internal/checker, program_packages.go into internal/compiler, scanner_jsx.go into internal/scanner,
# convert.go, convert_kinds.go and convert_checks.go into internal/parser, main.go as
# cmd/veslint_tsgo) and internal/api/session.go, internal/scanner/scanner.go, internal/parser/parser.go
# and checker.go, nodebuilderimpl.go, nodecopy.go and printer.go of internal/checker replaced by copies
# with session.patch, scanner.patch, parser.patch and checker.patch applied, and internal/printer/printer.go
# and five files of internal/transformers by copies with emit.patch applied: the checkout is only read.
#
# TYPESCRIPT_GO is the checkout (default build/upstream/typescript-go, the one tools/ uses), GO the
# Go toolchain (default `go`; 1.27.x, as go.mod asks). GOBUILDFLAGS are added to `go build`.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd -P)
root=$(cd "$here/../.." && pwd -P)
checkout=${TYPESCRIPT_GO:-$root/build/upstream/typescript-go}
go=${GO:-go}
want=715a8bf8d11b6ffac48be74167ea8caefa09e7a7
# Without a checkout (a fresh clone, CI), only the module `tsc` at that commit is fetched, without
# its tests' data (357 MB) and the test-only package fourslash.
if [[ ! -d $checkout/tsc ]]; then
	mkdir -p "$checkout"
	git -C "$checkout" init -q
	git -C "$checkout" remote add origin https://github.com/microsoft/TypeScript
	git -C "$checkout" sparse-checkout set --no-cone '/tsc/' '!/tsc/testdata/' '!/tsc/internal/fourslash/'
	git -C "$checkout" fetch -q --depth 1 --filter=blob:none origin "$want"
	git -C "$checkout" -c advice.detachedHead=false checkout -q FETCH_HEAD
fi
module=$(cd "$checkout/tsc" && pwd -P)
got=$(git -C "$module" rev-parse HEAD)
if [[ $got != "$want" ]]; then
	echo "build.sh: $module is at $got; veslint uses TypeScript 7.1.2 ($want)" >&2
	exit 1
fi
out=$here/out
mkdir -p "$out/mod"
# cgo runs in the directory of the package, so the command is a module of its own in out/mod (a
# copy of main.go) that uses the checkout's module through `replace`. Its path is under the
# checkout's (…/tsc/veslint_tsgo), so it may import the checkout's internal packages; api_inprocess.go
# is added to internal/api with an overlay, so the checkout is only read.
cp "$here/main.go" "$out/mod/main.go"
cp "$module/go.sum" "$out/mod/go.sum"
cat > "$out/mod/go.mod" <<MOD
module github.com/microsoft/TypeScript/tsc/veslint_tsgo

go 1.27

require github.com/microsoft/TypeScript/tsc v0.0.0

replace github.com/microsoft/TypeScript/tsc => $module
MOD
# session.patch gives the lint workers a checker each in the programs they share (api_inprocess.go).
# parser.patch makes TypeScript's parser read as TypeScript 6's does, typescript-estree's and so
# ESLint's, what 7 reads otherwise: `as` and `satisfies` before another operator (7.1 rejects
# `x < 0 as any ** 2`, microsoft/TypeScript#63527, 6.0.3 reads `((x < 0) as any) ** 2`), the JSDoc
# types, a module's statements with an `await` that it reads again, a type called `await`, and the
# errors of an escaped operator that starts a line, `keyof.a`, `typeof A.#a`, `<#a />`,
# ``super<T>`x` `` and a misspelled keyword; each change says so in the code (`veslint:`).
# scanner.patch ends a regular expression at U+2028 and U+2029, reads 7.1's keyword `source` as an
# identifier and the `0x` that ends a text as a number and a name, as TypeScript 6. The program and the
# converter share the parser, so both give ESLint's tree. checker.patch gives the types of TypeScript 6
# where 7 takes another one for the same code (an error reported while a type is being resolved, the
# properties assigned to a function, a constant a template uses before its declaration) and their text:
# where a long one is cut, and what is taken from the code of a declaration (checker_types.go).
# emit.patch makes what veslint_tsgo_transpile gives the text and the source map of TypeScript 6
# (`static constructor() {}`, `export {}` and `export =` in a namespace, the parentheses of
# `(-a as any) ** b` and `a ?? (b as any) || c`, the end of a class with static fields, the names a
# `using` of the top level moves); its copies are in out/emit, since internal/checker has a printer.go too.
# git applies the patches as `patch` would, outside any repository (GIT_CEILING_DIRECTORIES).
for file in api/session.go scanner/scanner.go parser/parser.go checker/checker.go checker/nodebuilderimpl.go \
	checker/nodecopy.go checker/printer.go; do
	rm -f "$out/${file#*/}"
	cp "$module/internal/$file" "$out/${file#*/}"
	chmod u+w "$out/${file#*/}"
done
(cd "$out" && GIT_CEILING_DIRECTORIES=$out git apply "$here/session.patch" "$here/scanner.patch" "$here/parser.patch" \
	"$here/checker.patch")
mkdir -p "$out/emit"
for file in printer/printer.go transformers/tstransforms/typeeraser.go transformers/tstransforms/runtimesyntax.go \
	transformers/estransforms/using.go transformers/estransforms/classfields.go transformers/moduletransforms/esmodule.go; do
	rm -f "$out/emit/${file##*/}"
	cp "$module/internal/$file" "$out/emit/${file##*/}"
	chmod u+w "$out/emit/${file##*/}"
done
(cd "$out/emit" && GIT_CEILING_DIRECTORIES=$out git apply "$here/emit.patch")
# The overlay's paths are absolute, so it is written per machine.
cat > "$out/overlay.json" <<JSON
{"Replace": {"$module/internal/api/veslint_inprocess.go": "$here/api_inprocess.go",
"$module/internal/api/veslint_fastjson.go": "$here/api_fastjson.go",
"$module/internal/api/veslint_rules.go": "$here/api_rules.go",
"$module/internal/api/session.go": "$out/session.go",
"$module/internal/checker/veslint_types.go": "$here/checker_types.go",
"$module/internal/checker/checker.go": "$out/checker.go",
"$module/internal/checker/nodebuilderimpl.go": "$out/nodebuilderimpl.go",
"$module/internal/checker/nodecopy.go": "$out/nodecopy.go",
"$module/internal/checker/printer.go": "$out/printer.go",
"$module/internal/compiler/veslint_packages.go": "$here/program_packages.go",
"$module/internal/scanner/scanner.go": "$out/scanner.go",
"$module/internal/scanner/veslint_jsx.go": "$here/scanner_jsx.go",
"$module/internal/parser/parser.go": "$out/parser.go",
"$module/internal/printer/printer.go": "$out/emit/printer.go",
"$module/internal/transformers/estransforms/using.go": "$out/emit/using.go",
"$module/internal/transformers/estransforms/classfields.go": "$out/emit/classfields.go",
"$module/internal/transformers/moduletransforms/esmodule.go": "$out/emit/esmodule.go",
"$module/internal/transformers/tstransforms/typeeraser.go": "$out/emit/typeeraser.go",
"$module/internal/transformers/tstransforms/runtimesyntax.go": "$out/emit/runtimesyntax.go",
"$module/internal/parser/veslint_convert.go": "$here/convert.go",
"$module/internal/parser/veslint_convert_kinds.go": "$here/convert_kinds.go",
"$module/internal/parser/veslint_convert_checks.go": "$here/convert_checks.go"}}
JSON
cd "$out/mod"
# The requirements of the checkout's go.mod, as `go mod tidy` would list them (without the network).
"$go" mod edit $(sed -n 's/^\t\([^ ]*\) \(v[^ ]*\).*/-require=\1@\2/p' "$module/go.mod" | tr '\n' ' ')
CGO_ENABLED=1 "$go" build -buildmode=c-archive -trimpath -buildvcs=false -overlay "$out/overlay.json" \
	${GOBUILDFLAGS:-} -o "$out/libveslint_tsgo.a" .
# Go starts its runtime from .init_array with the argc and argv glibc's loader gives those
# functions. musl gives none (golang/go#13492: it crashes before main), so there the archive's entry
# is renamed out of .init_array and veslint_tsgo.h calls it.
if [[ $(${CC:-cc} -dumpmachine) == *musl* ]]; then
	objcopy --rename-section .init_array=.veslint_go_start \
		--globalize-symbol=_rt0_amd64_linux_lib --globalize-symbol=_rt0_arm64_linux_lib "$out/libveslint_tsgo.a"
fi
