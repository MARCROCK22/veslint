declare const a: boolean, b: boolean, c: boolean, u: unknown;
declare function f(...values: unknown[]): number;
function conditions(x: boolean) {
	if (a && b) return 1;
	if (c) return 1;
	f();
	if (a ?? b) return 1;
	if (c && x) return 1;
	f();
	if (a ? b : c) return 1;
	if (c ? a : b) return 1;
	f();
	if (x = a) return 1;
	if (x = b) return 1;
	f();
	if ((a, b)) return 1;
	if (b, a) return 1;
	f();
	if (() => a) return 1;
	if (() => b) return 1;
	f();
	if (a && b as boolean) return 1;
	if ((a && b)!) return 1;
	f();
	if (!(a && b)) return 1;
	if (a === b) return 1;
	f();
	if (typeof u === 'string' && a) return u;
	if (typeof u === 'number' && a) return u;
}
function * yields() {
	if (yield a) return 1;
	if (yield) return 1;
}
// The tests of the rule that call the linter themselves (typed).
function comments(first: boolean, second: boolean, third: boolean) {
	if (a) { return; }
	if (b || c) { return; }
	if (first && second) { return; }
	if (second) { return; }
	// A separate reason.
	if (third) { return; }
	if (first) { return; }
}
function directive() { if (a) { return; }
/* global somethingElse */
if (b) { return; } }
