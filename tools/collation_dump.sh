#!/usr/bin/env bash
# tools/collation_dump.sh DIR: writes to DIR/collations.txt what tools/collation_dump.cpp reads of the
# collators of ICU 78.3, the one of Node 24 and 26, and leaves FractionalUCA.txt and metadata.txt in DIR
# too. It downloads the release of ICU to DIR (its libraries, its sources for the internal headers, and
# the sources of its data).
set -euo pipefail
cd "$(dirname "$0")/.."
dir=$(mkdir -p "$1" && cd "$1" && pwd)
release=https://github.com/unicode-org/icu/releases/download/release-78.3
curl -sSfL --retry 5 --retry-all-errors "$release/icu4c-78.3-Ubuntu22.04-x64.tgz" | tar -xz -C "$dir"
curl -sSfL --retry 5 --retry-all-errors "$release/icu4c-78.3-sources.tgz" | tar -xz -C "$dir"
curl -sSfL --retry 5 --retry-all-errors -o "$dir/metadata.txt" https://raw.githubusercontent.com/unicode-org/icu/release-78.3/icu4c/source/data/misc/metadata.txt
libraries=$(dirname "$(find "$dir" -name 'libicui18n.so.78' | head -1)")
source=$dir/icu/source
cp "$source/data/unidata/FractionalUCA.txt" "$dir"
g++ -std=c++17 -O1 -w -I "$source/common" -I "$source/i18n" -o "$dir/collation_dump" \
	tools/collation_dump.cpp "$source/i18n/collation.cpp" -L "$libraries" -licui18n -licuuc -licudata
LD_LIBRARY_PATH=$libraries "$dir/collation_dump" > "$dir/collations.txt"
