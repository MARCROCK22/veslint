#!/usr/bin/env bash
# tests/bench/profile.sh OUT veslint|oxlint PROJECT:SET...: where the CPU time of a linter goes on the
# projects and the rules of the benchmark (tests/bench/run.sh), in a machine of tools/lab.sh:
#
#   LAB_NAME=profile tools/lab.sh 'tests/bench/profile.sh "$out" veslint typescript:typed css:css'
#
# For each PROJECT:SET, OUT gets <tool>-<project>-<set>.folded.gz (perf's stacks, one a line with its
# samples; tools/profile_stacks.py reads them), .stat (perf stat) and, of the type checker in Go,
# .go.txt (pprof, by function); of veslint also .bench.json (--bench) and .methods (the requests to
# TypeScript). veslint is built as a release is, with symbols and frame pointers; oxlint, from its
# sources with its own profile `release-with-debug`, and its tsgolint is the published one.
set -euo pipefail
cd "$(dirname "$0")/../.."
ROOT=$(pwd)
BENCH=$ROOT/build/bench
out=$(realpath "$1") tool=$2
shift 2
V=${V:-$ROOT/vendor/v/v}
FREQUENCY=${FREQUENCY:-997}

# perf, of the kernel of the machine; a virtual one has no hardware counters, and samples by the clock.
if ! perf --version > /dev/null 2>&1; then
	sudo apt-get update -qq
	sudo apt-get install -y -qq "linux-tools-$(uname -r)" linux-tools-common > /dev/null
fi
sudo sysctl -q -w kernel.perf_event_paranoid=-1 kernel.kptr_restrict=0 kernel.perf_event_max_stack=512
perf --version
event=cycles
perf stat -e cycles true 2>&1 | grep -q 'not supported' && event=cpu-clock
echo "sampling by $event"

mapfile -t projects < <(printf '%s\n' "$@" | cut -d: -f1 | sort -u)
PREPARE=1 tests/bench/run.sh "${projects[@]}"
export VESLINT_ESLINT_DIR=$ROOT/build/eval/spider-byte

case $tool in
veslint)
	bundled=()
	[[ -f $(dirname "$V")/thirdparty/tcc/lib/libgc.a ]] || bundled=(-d use_bundled_libgc)
	time "$V" -prod -d gc_parallel_mark -cc gcc -cflags '-DLARGE_CONFIG=1 -g1 -fno-omit-frame-pointer' "${bundled[@]}" -o "$BENCH/veslint" .
	# veslint looks for TypeScript's package next to itself.
	ln -sfn "$ROOT/node_modules/@typescript" "$BENCH/node_modules/@typescript"
	command=("$BENCH/veslint")
	;;
oxlint)
	version=$(node -p "require('$BENCH/node_modules/oxlint/package.json').version")
	git clone -q --depth 1 --branch "oxlint_v$version" https://github.com/oxc-project/oxc "$BENCH/oxc"
	(cd "$BENCH/oxc" && RUSTFLAGS='-C force-frame-pointers=yes' cargo build -q --profile release-with-debug -p oxlint --bin oxlint --no-default-features --features allocator)
	command=("$BENCH/oxc/target/release-with-debug/oxlint")
	# tsgolint writes its own profile (its published binary has no symbols for perf).
	cat > "$BENCH/tsgolint" << SH
#!/usr/bin/env bash
exec "$BENCH/node_modules/@oxlint-tsgolint/linux-x64/tsgolint" "\$@" \${TSGOLINT_CPUPROF:+-cpuprof "\$TSGOLINT_CPUPROF"}
SH
	chmod +x "$BENCH/tsgolint"
	export OXLINT_TSGOLINT_PATH=$BENCH/tsgolint
	;;
*)
	echo "usage: tests/bench/profile.sh OUT veslint|oxlint PROJECT:SET..." >&2
	exit 2
	;;
esac

for one in "$@"; do
	project=${one%%:*} set=${one#*:}
	mapfile -t files < "$BENCH/results/$project.files"
	cd "${files[0]}"
	files=("${files[@]:1}")
	name=$out/$tool-$project-$set
	configs=$BENCH/configs/$set
	if [[ $tool == veslint ]]; then
		args=(--config "$configs/eslint.config.mjs")
	else
		args=(-c "$configs/.oxlintrc.json" --format json)
		[[ $set == syntactic ]] || args=(--type-aware "${args[@]}")
	fi
	run=("${command[@]}" "${args[@]}" "${files[@]}")
	# The first run keeps the resolved configuration.
	"${run[@]}" > "$name.out" 2> "$name.err" || true
	echo "== $one: $(wc -l < "$name.out") lines"
	perf stat -r 3 -o "$name.stat" -- "${run[@]}" > /dev/null 2>&1 || true
	grep -E 'elapsed|task-clock|user|sys|faults|instructions' "$name.stat" || true
	perf record -q -e "$event" -F "$FREQUENCY" -g -o "$BENCH/perf.data" -- "${run[@]}" > /dev/null 2>&1 || true
	perf script --no-inline -i "$BENCH/perf.data" -F comm,tid,ip,sym,dso 2> /dev/null | python3 "$ROOT/tools/profile_stacks.py" fold | gzip > "$name.folded.gz"
	rm -f "$BENCH/perf.data"
	if [[ $tool == veslint ]]; then
		"${run[@]}" --bench > /dev/null 2> "$name.bench.json" || true
		VESLINT_TSGO_PROFILE=$BENCH/go.prof "${run[@]}" > /dev/null 2>&1 || true
		[[ ! -f $BENCH/go.prof.methods ]] || mv "$BENCH/go.prof.methods" "$name.methods"
	elif [[ $set != syntactic ]]; then
		TSGOLINT_CPUPROF=$BENCH/go.prof "${run[@]}" > /dev/null 2>&1 || true
	fi
	if [[ -s $BENCH/go.prof ]]; then
		{
			go tool pprof -top -nodecount=120 "$BENCH/go.prof"
			go tool pprof -top -cum -nodecount=200 "$BENCH/go.prof"
		} > "$name.go.txt" 2> /dev/null || true
		mv "$BENCH/go.prof" "$name.go.prof"
	fi
	python3 "$ROOT/tools/profile_stacks.py" top "$name.folded.gz" 25
	cd "$ROOT"
done
