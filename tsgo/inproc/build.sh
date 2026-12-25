#!/usr/bin/env bash
# build.sh builds tsgo/inproc/out/libveslint_tsgo.a: TypeScript's API session as a C archive that
# veslint links (tsgo/inproc.c.v). It compiles the Go module `tsc` of the TypeScript checkout at the
# commit of the npm package veslint uses, with this directory's files added by `-overlay`
# (api_inprocess.go, api_fastjson.go and api_rules.go into internal/api, convert.go,
# convert_kinds.go and convert_checks.go into internal/parser, main.go as cmd/veslint_tsgo) and
# internal/api/session.go, internal/parser/parser.go, internal/printer/printer.go and five
# transformers (typeeraser.go, runtimesyntax.go, using.go, classfields.go and esmodule.go of
# internal/transformers) replaced by copies with session.patch, parser.patch and emit.patch applied: the checkout is only read.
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
# parser.patch makes TypeScript's parser read `as` and `satisfies` before another operator as
# TypeScript 6's parser does, typescript-estree's and so ESLint's: 7.1 rejects `x < 0 as any ** 2`
# (microsoft/TypeScript#63527), 6.0.3 reads `((x < 0) as any) ** 2`. It also gives four errors of
# syntax that 7.1.2 changed as 6.0.3 does (an escaped operator that starts a line, `keyof.a`,
# `<#a />` and ``super<T>`x` ``), and lets a module have a type called `await`. The program and the
# converter share the parser, so both give ESLint's tree. emit.patch makes what veslint_tsgo_transpile
# gives the text and the source map of TypeScript 6 (`static constructor() {}`, `export {}` and
# `export =` in a namespace, the parentheses of `(-a as any) ** b` and `a ?? (b as any) || c`, the end of a class with
# static fields, the names a `using` of the top level moves). git applies them as `patch` would,
# outside any repository (GIT_CEILING_DIRECTORIES).
rm -f "$out/session.go" "$out/parser.go" "$out/printer.go" "$out/typeeraser.go" "$out/runtimesyntax.go" "$out/using.go" "$out/classfields.go" "$out/esmodule.go"
cp "$module/internal/api/session.go" "$out/session.go"
cp "$module/internal/parser/parser.go" "$out/parser.go"
cp "$module/internal/printer/printer.go" "$module/internal/transformers/tstransforms/typeeraser.go" \
	"$module/internal/transformers/tstransforms/runtimesyntax.go" "$module/internal/transformers/estransforms/using.go" \
	"$module/internal/transformers/estransforms/classfields.go" "$module/internal/transformers/moduletransforms/esmodule.go" "$out/"
chmod u+w "$out/session.go" "$out/parser.go" "$out/printer.go" "$out/typeeraser.go" "$out/runtimesyntax.go" "$out/using.go" "$out/classfields.go" "$out/esmodule.go"
(cd "$out" && GIT_CEILING_DIRECTORIES=$out git apply "$here/session.patch" "$here/parser.patch" "$here/emit.patch")
# The overlay's paths are absolute, so it is written per machine.
cat > "$out/overlay.json" <<JSON
{"Replace": {"$module/internal/api/veslint_inprocess.go": "$here/api_inprocess.go",
"$module/internal/api/veslint_fastjson.go": "$here/api_fastjson.go",
"$module/internal/api/veslint_rules.go": "$here/api_rules.go",
"$module/internal/api/session.go": "$out/session.go",
"$module/internal/parser/parser.go": "$out/parser.go",
"$module/internal/printer/printer.go": "$out/printer.go",
"$module/internal/transformers/estransforms/using.go": "$out/using.go",
"$module/internal/transformers/estransforms/classfields.go": "$out/classfields.go",
"$module/internal/transformers/moduletransforms/esmodule.go": "$out/esmodule.go",
"$module/internal/transformers/tstransforms/typeeraser.go": "$out/typeeraser.go",
"$module/internal/transformers/tstransforms/runtimesyntax.go": "$out/runtimesyntax.go",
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
