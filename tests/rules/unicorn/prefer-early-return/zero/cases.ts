declare const a: boolean;
declare function f(...values: unknown[]): number;
function noBlock(value: number) {
	if (value) f(value);
}
function noBlockLines(value: number) {
	if (value)
		f(value);
}
function noBlockMultiline(value: number) {
	if (value)
		f(
			value,
		);
}
function block(value: number) {
	if (value) {
		f(value);
	}
}
function empty(value: number) {
	if (value) {
		;
	}
}
function returns(value: number) {
	if (value) return;
}
const arrow = (value: number) => { if (value) f(value) };
const nested = (value: number) => { if (value) if (a) f(value); };
