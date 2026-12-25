declare const a: boolean, target: {a: number}, u: unknown;
declare function f(...values: unknown[]): boolean;
const zero = 0;
const constant = 'ñ';
let variable = 1;

new Proxy(target, {
	set(target, key, value) {
		Reflect.set(target, key, value);
	},
	has() {
		return 1;
	},
	deleteProperty() {
		return;
	},
	defineProperty() {
		return true;
	},
	isExtensible: () => 0,
	preventExtensions: () => 'ñ😀',
	setPrototypeOf: function () {
		return undefined;
	},
	get() {
		return 1;
	},
});
new Proxy(target, {
	has: () => '',
	set: () => null,
	deleteProperty: () => ``,
	defineProperty: () => `a`,
	isExtensible: () => /a/,
	preventExtensions: () => 1n,
	setPrototypeOf: () => void 0,
});
new Proxy(target, {
	has: () => (1),
	set: () => /* c */ 1,
	deleteProperty: () => (1 as unknown as boolean),
	defineProperty: () => zero as unknown as boolean,
	isExtensible: () => constant === 'ñ',
	preventExtensions: () => constant as unknown as boolean,
	setPrototypeOf: () => variable as unknown as boolean,
});
new Proxy(target, {
	has: () => [] as never,
	set: () => ({}) as never,
	deleteProperty: () => (() => true) as never,
	defineProperty: () => (class {}) as never,
	isExtensible: () => new Boolean(true) as never,
	preventExtensions: () => `a${variable}` as never,
	setPrototypeOf: () => variable++ as never,
});
new Proxy(target, {
	has: () => [] ,
	set: () => ({}),
	deleteProperty: () => () => true,
	defineProperty: () => class {},
	isExtensible: () => new Boolean(true),
	preventExtensions: () => `a${variable}`,
	setPrototypeOf: () => variable++,
} as any);
new Proxy(target, {
	has: () => [] ,
	set: () => ({}),
	deleteProperty: () => () => true,
	defineProperty: () => class {},
	isExtensible: () => new Boolean(true),
	preventExtensions: () => `a${variable}`,
	setPrototypeOf: () => variable++,
});
new Proxy(target, {
	has: () => -variable,
	set: () => !variable,
	deleteProperty: () => delete (u as any).a,
	defineProperty: () => typeof variable,
	isExtensible: () => variable + 1,
	preventExtensions: () => variable < 1,
	setPrototypeOf: () => variable ** 2,
});
new Proxy(target, {
	has: () => variable = 1,
	set: () => variable += 1,
	deleteProperty: () => a ? 1 : true,
	defineProperty: () => a ? true : 0,
	isExtensible: () => a && 1,
	preventExtensions: () => a || 'b',
	setPrototypeOf: () => (f(), 1),
});
new Proxy(target, {
	has: () => (f(), f()),
	set: () => a ?? null,
	deleteProperty: () => f(),
	defineProperty: () => a ? f() : a,
	isExtensible: async () => true,
	* preventExtensions() { return true; },
	async setPrototypeOf() { return true; },
});
new Proxy(target, {
	has(target, key) {
		if (key === 'a') {
			return true;
		}
	},
	set() {
		if (a) {
			return true;
		} else {
			return false;
		}
	},
	deleteProperty() {
		throw new Error('a');
	},
	defineProperty() {
		process.exit(1);
	},
	isExtensible() {
		while (true) {
			f();
		}
	},
	preventExtensions() {
		try {
			return true;
		} catch {
			return false;
		}
	},
	setPrototypeOf() {
		try {
			return true;
		} finally {
			f();
		}
	},
});
new Proxy(target, {
	has() {
		const inner = () => { return 1; };
		return f(inner);
	},
	set(target, key, value) {
		switch (key) {
			case 'a':
				return true;
			case 'b':
				return 1;
			default:
				return false;
		}
	},
	deleteProperty() {
		switch (variable) {
			case 1:
				return true;
			default:
				throw new Error('a');
		}
	},
	defineProperty() {
		for (const item of [1]) {
			return Boolean(item);
		}
	},
	isExtensible() {
		label: {
			break label;
		}
	},
	preventExtensions() {
		return true;
		return 1;
	},
	setPrototypeOf() {
		if (a) process.exit(1);
		else return true;
	},
});
new Proxy(target, {
	'has': () => 1,
	['set']: () => 1,
	[`deleteProperty`]: () => 1,
	[constant]: () => 1,
	get isExtensible() { return () => 1; },
	...{preventExtensions: () => 1},
	setPrototypeOf: f as never,
});
Proxy.revocable(target, {
	has() { return 1; },
	set() {},
});
Proxy['revocable'](target, {has() { return 1; }});
Proxy.revocable?.(target, {has() { return 1; }});
Proxy?.revocable(target, {has() { return 1; }});
new Proxy(target, ({has() { return 1; }}));
new Proxy(target, {has() { return 1; }}, 1 as never);
new Proxy({has() { return 1; }}, target);
new Proxy(target);
(Proxy as any)(target, {has() { return 1; }});
const handler = {has() { return 1; }};
new Proxy(target, handler as never);
new globalThis.Proxy(target, {has() { return 1; }} as never);
new Proxy(target, {
	has() {
		return new Proxy(target, {
			set() {
				return 0;
			},
		});
	},
});
function shadowed(Proxy: new (...values: unknown[]) => unknown) {
	new Proxy(target, {has() { return 1; }});
}
function undefinedShadowed(undefined: boolean) {
	new Proxy(target, {has() { return undefined; }});
}
new Proxy<typeof target>(target, {
	has(): boolean {
		return (0 as unknown) as boolean;
	},
	set() {
		return NaN;
	},
	deleteProperty() {
		return Math.PI;
	},
	defineProperty() {
		return target.a;
	},
	isExtensible() {
		return {a: 1}.a;
	},
});
