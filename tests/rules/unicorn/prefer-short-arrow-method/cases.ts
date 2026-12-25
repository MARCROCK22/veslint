declare const key: string;
declare const other: { value: number };

// Reported.
export const object = {
	plain() {
		return 1;
	},
	async wait(value: number, ...rest: string[]): Promise<unknown> {
		return [value, rest];
	},
	[key]() {
		return 1;
	},
	[(key, 'x')]() {
		return 1;
	},
	'quoted-é'() {
		return '😀';
	},
	123() {
		return 1;
	},
	literal() {
		return { a: 1 };
	},
	member() {
		return { a: 1 }.a;
	},
	asserted() {
		return {} as Record<string, number>;
	},
	sequence() {
		return key, 1;
	},
	assignment() {
		return (other.value = 1);
	},
	parenthesized() {
		return (key);
	},
	// No fix: type parameters.
	generic<T>(value: T) {
		return value;
	},
	// No fix: a comment.
	commented() {
		// Why.
		return 1;
	},
	'__proto__x'() {
		return 1;
	},
	['__proto__']() {
		return 1;
	},
	defaulted({ a } = { a: 1 }, [b]: number[]) {
		return a + b;
	},
	get() {
		return 1;
	},
};
for (const { method } = { method() { return key in other; } }; ; ) {
	method();
}

// Not reported.
export const ignored = {
	empty() {},
	two() {
		const value = 1;
		return value;
	},
	nothing() {
		return;
	},
	*generator() {
		return 1;
	},
	get getter() {
		return 1;
	},
	set setter(value: number) {},
	__proto__() {
		return 1;
	},
	self() {
		return this;
	},
	parameter(this: Window) {
		return 1;
	},
	nested() {
		return function () {
			return arguments;
		};
	},
	target() {
		return new.target;
	},
	parent() {
		return super.toString();
	},
	evaluated() {
		return eval('1');
	},
	arrow: () => 1,
	property: function () {
		return 1;
	},
};
export class Service {
	method() {
		return 1;
	}
}
export const quotedPrototype = {
	'__proto__'() {
		return 1;
	},
};
// The evaluation order of a computed key.
{ const events: string[] = []; const object = {[(events.push("first"), events.push("second"), "foo")]() {return 1;}}; JSON.stringify([object.foo(), events]); }
