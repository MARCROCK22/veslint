declare const a: boolean;
declare function f(...values: unknown[]): number;
function guard(value: number) {
	if (value) return;
	f('ñ😀');
}
function guardBlock(value: number) {
	if (!value) {
		return;
	}

	f(value);
}
function returnsValue(value: number) {
	if (value) return 1;
	f(value);
}
function returnsUndefined(value: number) {
	if (value) return undefined;
	f(value);
}
function returnAfter(value: number) {
	if (value) return;
	return f(value);
}
const arrow = (value: number) => {
	f(value);
	if (value && a) return;
	f(value);
};
class A {
	method(value: number) {
		if (value as unknown) return;
		if (a) {
			f(value);
		}
	}
	chain(value: number) {
		if (value) return;
		if (a) return;
		f(value);
	}
}
function withElse(value: number) {
	if (value) return;
	else f(value);
}
function withElseBlock(value: number) {
	if (value) {
		return;
	} else {
		f(value);
	}
}
function withElseIf(value: number) {
	if (value) {
		return;
	} else if (a) {
		f(value);
	}
}
function comment(value: number) {
	if (value) return;
	// comment
	f(value);
}
function lexical(value: number) {
	if (value) return;
	const other = f(value);
}
function type(value: number) {
	if (value) return;
	type T = number;
}
function long(value: number) {
	if (value) return;
	if (a) {
		f(value);
		f(value);
	}
}
function afterDeclaration(value: number) {
	const other = value;
	if (other) return;
	f(other);
}
const nested = (value: number) => {
	if (value) return;
	(() => {
		if (a) return;
		f(value);
	})();
};
