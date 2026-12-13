#!/usr/bin/env bash
# Builds ./veslint for the Linux distributions with musl (Alpine) and the architecture of this
# machine, in a container of Alpine with Docker: a static binary, which needs no library of the
# system. The grammar is generated here, with the tree-sitter CLI of npm (a binary for glibc).
# V is built in vendor/v-musl.
set -euo pipefail
cd "$(dirname "$0")/.."
image=golang:1.27.4-alpine
if [[ ! -e /etc/alpine-release ]]; then
	make build/tree-sitter-typescript/tsx/src/parser.c
	exec docker run --rm -v "$PWD:/veslint" -w /veslint -e V_C_ERROR_BUG_REPORT_DISABLED=1 \
		-e OWNER="$(id -u):$(id -g)" "$image" \
		sh -c 'apk add --no-cache bash build-base coreutils git linux-headers perl >/dev/null && tools/build-musl.sh'
fi
git config --global --add safe.directory '*'
trap 'chown -R "$OWNER" .' EXIT
[[ -x vendor/v-musl/v ]] || tools/build-v.sh vendor/v-musl
make veslint V=vendor/v-musl/v
