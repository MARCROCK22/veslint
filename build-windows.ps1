# Builds veslint.exe on Windows x64 with MSYS2's UCRT64 gcc (PowerShell 7); the Makefile is
# Linux-only. See README, "Building from source", and internals.md, "Windows". The patched grammar in build/tree-sitter-typescript is copied
# from a Linux checkout that ran `make deps` (regenerating it needs the tree-sitter CLI), and it must
# be the one of patches/tree-sitter-typescript.patch. Delete a .a, or vendor/v, to rebuild it.
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true

# Write-Text writes a file without a final line break. Set-Content's -NoNewline is a dynamic
# parameter of the FileSystem provider, which the CI's PowerShell did not offer for a new file
# ("A parameter cannot be found that matches parameter name 'NoNewline'"); .NET needs a full
# path, since its current directory is not PowerShell's location.
function Write-Text([string]$Path, [string]$Text) {
	$full = [System.IO.Path]::GetFullPath((Join-Path (Get-Location).Path $Path))
	[System.IO.File]::WriteAllText($full, $Text)
}
Set-Location $PSScriptRoot

# V at a commit of github.com/vlang/v (an older V does not parse the project), bootstrapped as its
# GNUmakefile does on Windows, from the C of the vlang/vc commit generated from that commit (its
# paths made portable by vc_compat_uint.ps1), with patches/v.patch: no other V is needed.
$vCommit = 'd64aefcd96599314b4d8c5b5ce6bb821abbf0795'
$vcCommit = '9fa34238aa72221d443658b28455007480be0389'
$v = 'vendor/v/v.exe'
if (-not (Test-Path $v)) {
	git init --quiet vendor/v
	git -C vendor/v fetch --quiet --depth 1 https://github.com/vlang/v $vCommit
	git -C vendor/v checkout --quiet FETCH_HEAD
	git -C vendor/v apply --ignore-whitespace "$PSScriptRoot/patches/v.patch"
	git init --quiet vendor/v/vc
	git -C vendor/v/vc fetch --quiet --depth 1 https://github.com/vlang/vc $vcCommit
	git -C vendor/v/vc checkout --quiet FETCH_HEAD
	Push-Location vendor/v
	try {
		powershell -NoProfile -ExecutionPolicy Bypass -File cmd/tools/vc_compat_uint.ps1 -Source vc/v_win.c -Destination vc/v_win_compat.c
		gcc -DCUSTOM_DEFINE_v1_fallback -std=c99 -municode -w -o v1.exe vc/v_win_compat.c -lws2_32 -lbcrypt
		# gcc in every stage: without -cc, V on Windows looks for a C compiler of its own choosing.
		./v1.exe -no-parallel -cc gcc -o v2.exe -gc none cmd/v
		./v2.exe -nocache -cc gcc -o v.exe -gc none cmd/v
		Remove-Item v1.exe, v2.exe, vc/v_win_compat.c
	} finally {
		Pop-Location
	}
}

# The grammar copied from Linux has to be the one of the patch: `make` writes the SHA-256 of the
# patch it generated it from next to it (with LF line endings, as in the repository).
$stamp = 'build/tree-sitter-typescript/patch.sha256'
if (-not (Test-Path $stamp)) {
	throw "missing ${stamp}: copy build/tree-sitter-typescript from a Linux checkout that ran ``make deps``"
}
$patch = [IO.File]::ReadAllBytes("$PSScriptRoot/patches/tree-sitter-typescript.patch")
$patch = [Text.Encoding]::UTF8.GetBytes([Text.Encoding]::UTF8.GetString($patch).Replace("`r`n", "`n"))
$hash = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($patch)).ToLower()
if ((Get-Content $stamp -Raw).Trim() -ne $hash) {
	throw "build/tree-sitter-typescript was generated from another patches/tree-sitter-typescript.patch: copy it again from a Linux checkout of this commit that ran ``make deps``"
}

if (-not (Test-Path node_modules/@typescript/typescript-win32-x64/lib/tsc.exe)) { npm ci --omit=dev }

# tree-sitter at the tag of the Makefile (vendor/ is not in the repository).
$ts = 'vendor/tree-sitter'
if (-not (Test-Path $ts)) {
	$tsTag = (Select-String -Path Makefile -Pattern '^TS_TAG\s*:?=\s*(\S+)').Matches[0].Groups[1].Value
	git clone --quiet --depth 1 --branch $tsTag https://github.com/tree-sitter/tree-sitter $ts
}
if (-not (Test-Path "$ts/libtree-sitter.a")) {
	# Same flags as vendor/tree-sitter/Makefile, on its single-file build (lib.c includes the rest).
	gcc -O3 -std=c11 -fvisibility=hidden -D_POSIX_C_SOURCE=200112L -D_DEFAULT_SOURCE -D_BSD_SOURCE `
		"-I$ts/lib/src" "-I$ts/lib/src/wasm" "-I$ts/lib/include" -c "$ts/lib/src/lib.c" -o build/tree-sitter-lib.o
	ar rcs "$ts/libtree-sitter.a" build/tree-sitter-lib.o
}

# The library of the grammar, rebuilt when the grammar comes from another patch.
$built = 'build/libtree-sitter-typescript.sha256'
if (-not (Test-Path build/libtree-sitter-typescript.a) -or -not (Test-Path $built) -or
	(Get-Content $built -Raw).Trim() -ne $hash) {
	$objs = foreach ($dialect in 'typescript', 'tsx') {
		$src = "build/tree-sitter-typescript/$dialect/src"
		foreach ($file in 'parser', 'scanner') {
			gcc -O2 -std=c11 "-I$src" -c "$src/$file.c" -o "build/$dialect-$file.o"
			"build/$dialect-$file.o"
		}
	}
	Remove-Item -ErrorAction SilentlyContinue build/libtree-sitter-typescript.a
	ar rcs build/libtree-sitter-typescript.a @objs
	Write-Text $built $hash
}

# TypeScript's API session, linked into veslint.exe (tsgo/inproc.c.v), as tsgo/inproc/build.sh builds
# it on Linux: the Go module `tsc` of the commit of the npm package veslint uses (fetched without
# its tests when there is no checkout), compiled with Go 1.27 and this gcc as a C archive, with
# tsgo/inproc/main.go as a module of its own, api_*.go added to internal/api and convert*.go to internal/parser by an overlay (with parser.go, the printer and five transformers patched)
# and internal/api/session.go replaced by a copy with session.patch applied. Rebuilt when one of
# tsgo/inproc's sources is newer than the archive.
$tsCommit = '715a8bf8d11b6ffac48be74167ea8caefa09e7a7'
$checkout = 'build/upstream/typescript-go'
if (-not (Test-Path "$checkout/tsc")) {
	New-Item -ItemType Directory -Force $checkout | Out-Null
	git -C $checkout init --quiet
	git -C $checkout remote add origin https://github.com/microsoft/TypeScript
	git -C $checkout sparse-checkout set --no-cone '/tsc/' '!/tsc/testdata/' '!/tsc/internal/fourslash/'
	git -C $checkout fetch --quiet --depth 1 --filter=blob:none origin $tsCommit
	git -C $checkout -c advice.detachedHead=false checkout --quiet FETCH_HEAD
}
$module = (Resolve-Path "$checkout/tsc").Path.Replace('\', '/')
if ((git -C $module rev-parse HEAD) -ne $tsCommit) {
	throw "$module is not at $tsCommit (TypeScript 7.1.2, the one veslint uses)"
}
$inproc = (Resolve-Path tsgo/inproc).Path.Replace('\', '/')
$archive = 'tsgo/inproc/out/libveslint_tsgo.a'
$sources = 'main.go', 'api_inprocess.go', 'api_fastjson.go', 'api_rules.go', 'convert.go', 'convert_kinds.go', 'convert_checks.go', 'session.patch', 'parser.patch', 'emit.patch', 'build.sh' | ForEach-Object { Get-Item "tsgo/inproc/$_" }
if (-not (Test-Path $archive) -or
	($sources | Where-Object { $_.LastWriteTime -gt (Get-Item $archive).LastWriteTime })) {
	$mod = 'tsgo/inproc/out/mod'
	New-Item -ItemType Directory -Force $mod | Out-Null
	Copy-Item tsgo/inproc/main.go, "$module/go.sum" $mod
	Write-Text "$mod/go.mod" ("module github.com/microsoft/TypeScript/tsc/veslint_tsgo`n`ngo 1.27`n`n" +
		"require github.com/microsoft/TypeScript/tsc v0.0.0`n`nreplace github.com/microsoft/TypeScript/tsc => $module`n")
	# git applies the patch as `patch` would, outside any repository (GIT_CEILING_DIRECTORIES).
	$out = (Resolve-Path tsgo/inproc/out).Path.Replace('\', '/')
	Copy-Item -Force "$module/internal/api/session.go" "$out/session.go"
	Set-ItemProperty "$out/session.go" -Name IsReadOnly -Value $false
	# parser.patch: TypeScript 6's reading of `as` before an operator (build.sh says why).
	Copy-Item -Force "$module/internal/parser/parser.go" "$out/parser.go"
	Set-ItemProperty "$out/parser.go" -Name IsReadOnly -Value $false
	# emit.patch: the JavaScript and the source map TypeScript 6 writes (build.sh says where).
	foreach ($file in 'printer/printer.go', 'transformers/tstransforms/typeeraser.go', 'transformers/tstransforms/runtimesyntax.go', 'transformers/estransforms/using.go', 'transformers/estransforms/classfields.go', 'transformers/moduletransforms/esmodule.go') {
		$copy = "$out/$(Split-Path -Leaf $file)"
		Copy-Item -Force "$module/internal/$file" $copy
		Set-ItemProperty $copy -Name IsReadOnly -Value $false
	}
	Push-Location $out
	try {
		$env:GIT_CEILING_DIRECTORIES = $out
		git apply "$inproc/session.patch"
		if ($LASTEXITCODE -ne 0) { throw 'tsgo/inproc/session.patch does not apply' }
		git apply "$inproc/parser.patch"
		if ($LASTEXITCODE -ne 0) { throw 'tsgo/inproc/parser.patch does not apply' }
		git apply "$inproc/emit.patch"
		if ($LASTEXITCODE -ne 0) { throw 'tsgo/inproc/emit.patch does not apply' }
	} finally {
		Remove-Item Env:GIT_CEILING_DIRECTORIES
		Pop-Location
	}
	Write-Text tsgo/inproc/out/overlay.json `
		("{`"Replace`": {`"$module/internal/api/veslint_inprocess.go`": `"$inproc/api_inprocess.go`", " +
		"`"$module/internal/api/veslint_fastjson.go`": `"$inproc/api_fastjson.go`", " +
		"`"$module/internal/api/veslint_rules.go`": `"$inproc/api_rules.go`", " +
		"`"$module/internal/parser/veslint_convert.go`": `"$inproc/convert.go`", " +
		"`"$module/internal/parser/veslint_convert_kinds.go`": `"$inproc/convert_kinds.go`", " +
		"`"$module/internal/parser/veslint_convert_checks.go`": `"$inproc/convert_checks.go`", " +
		"`"$module/internal/api/session.go`": `"$out/session.go`", " +
		"`"$module/internal/parser/parser.go`": `"$out/parser.go`", " +
		"`"$module/internal/printer/printer.go`": `"$out/printer.go`", " +
		"`"$module/internal/transformers/estransforms/using.go`": `"$out/using.go`", " +
		"`"$module/internal/transformers/estransforms/classfields.go`": `"$out/classfields.go`", " +
		"`"$module/internal/transformers/moduletransforms/esmodule.go`": `"$out/esmodule.go`", " +
		"`"$module/internal/transformers/tstransforms/typeeraser.go`": `"$out/typeeraser.go`", " +
		"`"$module/internal/transformers/tstransforms/runtimesyntax.go`": `"$out/runtimesyntax.go`"}}")
	# The requirements of the checkout's go.mod, as `go mod tidy` would list them.
	$requires = (Select-String -Path "$module/go.mod" -Pattern '^\t(\S+) (v\S+)').Matches |
		ForEach-Object { "-require=$($_.Groups[1].Value)@$($_.Groups[2].Value)" }
	Push-Location $mod
	try {
		go mod edit @requires
		$env:CGO_ENABLED = '1'
		go build -buildmode=c-archive -trimpath -buildvcs=false -overlay ../overlay.json -o ../libveslint_tsgo.a .
	} finally {
		Pop-Location
	}
}

# Not -prod: with MSYS2's gcc 14.2 every optimized build breaks some rule, a different one each
# (-O3 -flto: consistent-type-assertions crashes; -O2 -flto: it gives wrong findings; -O3 without
# LTO: no-unnecessary-type-parameters crashes). Unoptimized, every rule gives exactly its expected
# output, and a run takes the same time: tsgo is most of it.
# LARGE_CONFIG, as the Makefile builds it on Linux: libgc grows its heap up to 16 MiB at a time.
& $v -cc gcc -cflags '-DLARGE_CONFIG=1' -o veslint.exe .
