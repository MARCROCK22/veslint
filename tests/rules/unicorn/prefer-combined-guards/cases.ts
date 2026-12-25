declare const a: boolean, b: boolean, c: boolean, u: unknown;
declare function f(...values: unknown[]): number;
declare const list: number[];

function returns() {
	if (a) return;
	if (b) return;
}
function returnsValue() {
	if (a) {
		return 'ñ😀';
	}

	if (b) {
		return 'ñ😀';
	}
	f();
}
function three() {
	if (a) return 1;
	if (b) return 1;
	if (c) return 1;
	return 2;
}
function different() {
	if (a) return 1;
	if (b) return 2;
	if (c) throw new Error('a');
	if (a) throw new Error('a');
	if (b) throw new Error('b');
}
function whitespace() {
	if (a) return f(1, 2);
	if (b) return f(1,2);
}
function blocks() {
	if (a) return 1;
	if (b) { return 1; }
	f();
	if (a) { return 1; }
	if (b) return 1
	f();
}
function mixed() {
	if (a) { return 1; } if (b) { return 1; }
}
function loops() {
	for (const item of list) {
		if (a) continue;
		if (item) continue;
		if (b) break;
		if (item) break;
	}
	outer: for (const item of list) {
		for (;;) {
			if (item) continue outer;
			if (a) continue outer;
			if (b) continue;
			if (c) break outer;
			if (item) break outer;
		}
	}
}
function processExit() {
	if (a) process.exit(1);
	if (b) process.exit(1);
	if (a) {
		process.exit();
	}
	if (b) {
		process.exit();
	}
}
function shadowed(process: {exit(): void}) {
	if (a) process.exit();
	if (b) process.exit();
}
function conditions(x: boolean, y: boolean | undefined) {
	if (a && b) return 1;
	if (c) return 1;
	f();
	if (a || b) return 1;
	if (c || x) return 1;
	f();
	if ((a || b)) return 1;
	if ((c)) return 1;
	f();
	if (a ?? b) return 1;
	if (c) return 1;
	f();
	if (!a) return 1;
	if (!(b)) return 1;
	f();
	if (!(a || b)) return 1;
	if (c) return 1;
	f();
	if (!(a && b)) return 1;
	if (c) return 1;
	f();
	if (a ? b : c) return 1;
	if (c) return 1;
	f();
	if (x = a) return 1;
	if (b) return 1;
	f();
	if ((a, b)) return 1;
	if (b) return 1;
	f();
	if (a as boolean) return 1;
	if (b!) return 1;
	f();
	if (u instanceof Error) return 1;
	if (typeof u === 'string') return 1;
	f();
	if (a === b) return 1;
	if (y satisfies boolean | undefined) return 1;
	f();
	if (<boolean>a) return 1;
	if ((b as boolean)) return 1;
}
async function awaits() {
	if (await a) return 1;
	if (await (b || c)) return 1;
	f();
	if (await (a && b)) return 1;
	if (b) return 1;
}
function * yields() {
	if (yield a) return 1;
	if (b) return 1;
}
function comments() {
	// first
	if (a) return 1;
	if (b) return 1;
	f();
	if (a) return 1;
	// second
	if (b) return 1;
	f();
	if (a) return 1; // third
	if (b) return 1;
	f();
	if (a) return 1;
	if (b) return 1; // fourth
	f();
	if (a) return 1;
	if (/* fifth */ b) return 1;
}
function narrowing(x: string | number | undefined, y: {a: string} | {a: number}) {
	if (typeof x === 'string') return x;
	if (typeof x === 'number') return x;
	f();
	if (a) return x;
	if (b) return x;
	f();
	if (typeof y.a === 'string') return y.a;
	if (b) return y.a;
	f();
	if (typeof x === 'undefined') return y;
	if (b) return y;
	f();
	if (x instanceof Object) return f(x);
	if (a) return f(x);
}
function noNarrowing(x: any, y: unknown) {
	if (typeof x === 'string') return x;
	if (typeof x === 'number') return x;
	f();
	if (typeof y === 'string') return f(y);
	if (typeof y === 'number') return f(y);
	f();
	if (y === 1) return f<string>('a');
	if (y === 2) return f<string>('a');
}
class A {
	value: string | undefined;
	method(): unknown {
		if (a) return this;
		if (b) return this;
		if (this.value) return this.value;
		if (c) return this.value;
		if (a) return this.method();
		if (b) return this.method();
		return 1;
	}
	static {
		if (a) throw new Error('a');
		if (b) throw new Error('a');
	}
}
function templates() {
	if (a) return `a${b}`;
	if (c) return `a${b}`;
	f();
	if (a) return String.raw`a`;
	if (c) return String.raw`a`;
	f();
	if (a) return () => String.raw`a`;
	if (c) return () => String.raw`a`;
	f();
	if (a) return () => { return
1 };
	if (c) return () => { return
1 };
}
function types() {
	if (a) return f(1 as number);
	if (b) return f(1 as number);
	f();
	if (a) return ((value: number) => value) as unknown;
	if (b) return ((value: number) => value) as unknown;
}
function several() {
	if (a) {
		f();
		return 1;
	}
	if (b) {
		f();
		return 1;
	}
}
function elses() {
	if (a) return 1; else f();
	if (b) return 1;
	if (c) return 1; else f();
	if (a) {}
	if (b) {}
}
function semicolons() {
	if (a) return
	if (b) return
	;[1].map(value => value)
}
function switches(value: number) {
	switch (value) {
		case 1:
			if (a) return 1;
			if (b) return 1;
		case 2:
			if (c) return 1;
	}
}
if (a) throw new Error('ñ');
if (b) throw new Error('ñ');
if (a) f(); else if (b) throw new Error('a');
if (b) throw new Error('a');
// The tests of the rule that call the linter themselves (typed).
function repeated() { if (a) { return; } if (b) { return; } if (c) { return; } }
function repeatedArray(first: boolean, second: boolean, third: boolean) { if (first) { return []; } if (second) { return []; } if (third) { return []; } }
function propertyNames(first: boolean, second: boolean) { if (first) { return {value: {nested: 1}}; } if (second) { return {value: {nested: 1}}; } }
function asConst(first: boolean, second: boolean) { if (first) { return [] as const; } if (second) { return [] as const; } }
function methodName(first: boolean, second: boolean) {
	if (first) {
		return {} as {method(): number};
	}
	if (second) {
		return {} as {method(): number};
	}
}
function computedProperty(key: 'a' | 'b') {
	if (key === 'a') {
		return {} as {[key]: number};
	}
	if (key === 'b') {
		return {} as {[key]: number};
	}
}
const narrow: (key: 'a' | 'b') => {a: number} | {b: number} | undefined = computedProperty;
function computedMethod(key: 'a' | 'b') {
	if (key === 'a') { return {} as {[key](): number}; }
	if (key === 'b') { return {} as {[key](): number}; }
}
function boundaries(value: string | number, first: boolean, second: boolean) {
	if (first) {
		return value;
	}
	if (second) {
		return value;
	}
	if (typeof value === 'number') {
		return value;
	}
}
function boundariesFixed(value: string | number, first: boolean, second: boolean) {
	if (first || second) {
		return value;
	}
	if (typeof value === 'number') {
		return value;
	}
}
function imported(first: boolean, second: boolean) { if (first) { return Number.parseInt('1'); } if (second) { return Number.parseInt('1'); } }
function elseIf(first: boolean, second: boolean) {
	if (first) {
		return false;
	} else if (second) {
		return false;
	}
	return true;
}
function exits(first: boolean, second: boolean) {
	for (let index = 0; index < 2; index++) {
		if (f('first', first)) { return f(); }
		if (f('second', second)) { return f(); }
		f();
		if (f('first', first)) { throw f(); }
		if (f('second', second)) { throw f(); }
		f();
		if (f('first', first)) { break; }
		if (f('second', second)) { break; }
		f();
		if (f('first', first)) { continue; }
		if (f('second', second)) { continue; }
		f();
	}
}
function directive() { if (a) { return; }
/* global somethingElse */
if (b) { return; } }
