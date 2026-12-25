// A direct `eval()` in the block of the variable's scope, and in others
export {};
function direct() {
	const result = Object.fromEntries([['a', 1]]);
	eval('result');
	return result.a;
}
function nested() {
	const result = Object.fromEntries([['a', 1]]);
	return () => eval('result') + result.a;
}
function outside(eval: (code: string) => unknown) {
	const result = Object.fromEntries([['a', 1]]);
	return eval('1') ? result.a : result.b;
}
function indirect() {
	const result = Object.fromEntries([['a', 1]]);
	(0, eval)('1');
	return result.a;
}
function block() {
	{
		const result = Object.fromEntries([['a', 1]]);
		result.a = 2;
	}
	eval('1');
}
