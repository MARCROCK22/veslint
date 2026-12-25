declare const a: boolean, b: boolean, array: number[];
declare function f(...values: unknown[]): number;
declare function useMemo<T>(callback: () => T): T;
declare const React: {useMemo: typeof useMemo}, react: {useMemo: typeof useMemo};

function simple() {
	const value = 1;
	if (a) return;
	f(value);
}
function text() {
	const value = 'ñ😀';
	if (a) {
		return;
	}
	f(value);
}
function template() {
	let value = `a`;
	if (a) {
		return;
	}
	value = f(value) as unknown as string;
}
function noInitializer() {
	let value: number;
	if (a) {
		return;
	}
	value = 1;
	f(value);
}
function several() {
	const first = 1, second = 2;
	if (a) return;
	f(first, second);
}
function call() {
	const value = f();
	if (a) return;
	f(value);
}
function notNext() {
	const value = 1;
	const call = f();
	f();
	if (a) return;
	f(value, call);
}
function usedInGuard() {
	const value = 1;
	if (value) return;
	f(value);
}
function usedInBranch() {
	const value = 1;
	if (a) return value;
	return f(value);
}
function usedBefore() {
	const value = 1;
	f(value);
	if (a) return;
	f(value);
}
function unused() {
	const value = 1;
	if (a) return;
	f();
}
function typeQuery() {
	const value = 1;
	const other = 2;
	if (a) return;
	f({} as typeof value);
	f({} as typeof other, other);
}
function typeQueryInGuard() {
	const value = 1;
	if (f({} as typeof value)) return;
	f(value);
}
function sideEffects() {
	const value = array.pop();
	if (array.length > 0) return;
	f(value);
}
function sideEffectsInGuard() {
	const first = array[0];
	if (array.shift()) return;
	f(first);
}
function noSideEffects() {
	const first = array[0];
	if (array.length === 0) return;
	f(first);
}
function otherSideEffects() {
	const first = array[0];
	if (f()) return;
	f(first);
}
function destructured() {
	const {length} = array;
	if (a) return;
	f(length);
}
function hooks() {
	const first = useMemo(() => 1);
	const second = React.useMemo(() => 1);
	const third = react.useMemo(() => 1);
	const fourth = React['useMemo'](() => 1);
	if (a) return;
	f(first, second, third, fourth);
}
async function suspends() {
	const value = await f();
	if (a) return;
	f(value);
}
async function suspendsInFunction() {
	const value = async () => await f();
	if (a) return;
	f(value);
}
function * yields() {
	const value: number = yield 1;
	if (a) return;
	f(value);
}
function elses() {
	const value = 1;
	if (a) {
		f();
	} else {
		return;
	}
	f(value);
}
function bothExit() {
	const value = 1;
	if (a) {
		return;
	} else {
		throw new Error('a');
	}
	f(value);
}
function noneExits() {
	const value = 1;
	if (a) {
		f();
	}
	if (b) return;
	f(value);
}
function hoisted() {
	const value = 1;
	const other = 2;
	if (f()) return;
	function inner() {
		f(value);
	}
	const arrow = () => f(other);
	inner();
	arrow();
}
function hoistedWithoutCalls() {
	const value = 1;
	if (a) return;
	function inner() {
		f(value);
	}
	inner();
}
function comments() {
	// first
	const value = 1;
	if (a) return;
	f(value);
}
function commentsBetween() {
	const value = 1; // first
	if (a) return;
	f(value);
}
function commentsInside() {
	const value = /* first */ 1;
	if (a) return;
	f(value);
}
function commentsAfter() {
	const value = 1;
	if (a) return; // first
	f(value);
}
function commentsInGuard() {
	const value = 1;
	if (a) {
		// first
		return;
	}
	f(value);
}
function semicolons() {
	const value = 1
	if (a) return
	f(value)
}
function semicolonNext() {
	const value = 1
	if (a) return
	;[value].map(item => item)
}
function semicolonHazard() {
	const value = 1
	if (a) { return }
	(f as (value: number) => number)(value);
}
function sameLine() { const value = 1; if (a) return; f(value); }
function sameLineNoSemicolon() {
	const value = 1; if (a) return
	f(value)
}
function sameLineNext() {
	const value = 1
	if (a) { return; } f(value);
}
function loops() {
	for (const item of array) {
		const value = 1; if (item) continue
		f(value)
	}
	while (a) {
		const value = 1; if (b) break
		f(value);
	}
}
function exhaustive(x: 1 | 2) {
	const value = 1;
	if (a) {
		switch (x) {
			case 1:
				return;
			default:
				throw new Error('a');
		}
	}
	f(value);
}
function tries() {
	const value = 1;
	if (a) {
		try {
			f();
		} finally {
			return;
		}
	}
	f(value);
}
function processExit() {
	const value = 1;
	if (a) {
		process.exit(1);
	}
	f(value);
}
function blocks() {
	{
		const value = 1;
		if (a) return;
		f(value);
	}
	switch (f()) {
		case 1:
			const value = 1;
			if (a) return;
			f(value);
	}
}
function usings() {
	using resource = {[Symbol.dispose]() {}};
	var old = 1;
	if (a) return;
	f(resource, old);
}
function twoGuards() {
	const first = 1;
	if (a) return;
	const second = 2;
	if (b) return;
	f(first, second);
}
class A {
	static {
		const value = 1;
		if (a) throw new Error('a');
		f(value);
	}
}
namespace N {
	const value = 1;
	if (a) throw new Error('a');
	f(value);
}
const top1 = 1;
if (a) throw new Error('a');
f(top1);
declare const ambient: number;
if (b) throw new Error('a');
f(ambient);
