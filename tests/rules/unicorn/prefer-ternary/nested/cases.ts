// unicorn/prefer-ternary with checkNestedTernaries (81.0.2): branches and tests that have a ternary.
declare let test: boolean, other: boolean, a: number, b: number, c: number, value: number;
export function returned() {
	if (test) { return other ? a : b; } else { return c; }
}
export function tested() {
	if (test ? other : a) { return b; } else { return c; }
}
if (test) { value = other ? a : b; } else { value = c; }
if (test) { value = a; } else { value = other ? b : c; }
export async function awaited(f: () => Promise<void>, g: () => Promise<void>) {
	if (test) { await (other ? f() : g()); } else { await g(); }
}
