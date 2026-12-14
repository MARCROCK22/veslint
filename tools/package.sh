#!/usr/bin/env bash
# Writes dist/veslint-<version>-<platform>.tar.gz, the archive of a release for Linux or macOS: ./veslint
# and, where it looks for it, the TypeScript 7 compiler of the platform. The version is that of the tag
# (GITHUB_REF_NAME) without its `v`.
set -euo pipefail
cd "$(dirname "$0")/.."
platform=$1
name=veslint-${GITHUB_REF_NAME#v}-$platform
compiler=typescript-${platform%-musl}
mkdir -p "dist/$name/node_modules/@typescript"
cp veslint README.md "dist/$name/"
cp -r "node_modules/@typescript/$compiler" "dist/$name/node_modules/@typescript/"
tar -C dist -czf "dist/$name.tar.gz" "$name"
