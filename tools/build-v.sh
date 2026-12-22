#!/usr/bin/env bash
# Builds the V veslint is built with in DIR (vendor/v by default), from its sources: a commit of
# github.com/vlang/v, with patches/v.patch, and the commit of github.com/vlang/vc generated from it
# (also in build-windows.ps1).
set -euo pipefail
v_commit=d64aefcd96599314b4d8c5b5ce6bb821abbf0795
vc_commit=9fa34238aa72221d443658b28455007480be0389
dir=${1:-vendor/v}
patch=$(cd "$(dirname "$0")/.." && pwd)/patches/v.patch
git init -q "$dir"
git -C "$dir" fetch -q --depth 1 https://github.com/vlang/v "$v_commit"
git -C "$dir" checkout -q FETCH_HEAD
git -C "$dir" apply "$patch"
git init -q "$dir/vc"
git -C "$dir/vc" fetch -q --depth 1 https://github.com/vlang/vc "$vc_commit"
git -C "$dir/vc" checkout -q FETCH_HEAD
cd "$dir"
# As V's GNUmakefile does, with the vc commit pinned.
sh ./cmd/tools/vc_compat.sh ./vc/v.c cc -DCUSTOM_DEFINE_v1_fallback -std=c99 -w -o v1 -- -lm -lpthread
./v1 -no-parallel -o v2 -gc none cmd/v
./v2 -nocache -o v -gc none cmd/v
rm v1 v2
