// Reported, with the fix.
class A {
	constructor() {
		this.a = 1;
	}
	a: number;
}
class B {
	b: string;
	constructor() {
		this.b = 'b';
	}
}
class C {
	c;
	constructor() {
		;
		this.c = `c`;
	}
}
class D {
	private d;
	constructor() { this.d = null; }
}
class E {
	declare x: number;
	#e;
	constructor() {
		this.#e = true;
	}
	other = 1
}
class F {
	f = 0
	constructor() {
		this.f = 2; this.f++;
	}
}

// Reported, with the suggestion.
class G {
	g = 0;
	constructor() {
		this.g = 1;
	}
}

// Reported, without a fix.
class H {
	declare h: number;
	constructor() {
		this.h = 1;
	}
}
class I {
	i!: number;
	constructor() {
		this.i = 1;
	}
}
abstract class J {
	abstract j: number;
	constructor() {
		this.j = 1;
	}
}
class K {
	get k() {
		return 0;
	}
	set k(value) {
		void value;
	}
	constructor() {
		this.k = 1;
	}
}
class L {
	constructor() {
		this.l = /* c */ 1;
	}
	l: number;
}
class M {
	m = 1;
	m = 2;
	constructor() {
		this.m = 3;
	}
}

// Not reported.
class N {
	constructor(private n: number) {
		this.n = 1;
	}
}
class O {
	o: number;
	constructor() {
		this.o += 1;
	}
}
class P {
	p: number;
	constructor(value: number) {
		this.p = value;
	}
}
class Q {
	static q: number;
	constructor() {
		Q.q = 1;
	}
}
class R {
	r: string;
	constructor(suffix: string) {
		this.r = `value${suffix}`;
	}
}

export { A, B, C, D, E, F, G, H, I, J, K, L, M, N, O, P, Q, R };

// Reported, with the fix that adds the field.
export class S {
	constructor() {
		this.s = 1;
	}
}
export class T {
	constructor() {
		this.t = 'x';
	}
	x = 1 }
export const U = class { constructor() { this.u = 2; } };

// 81.0.2: literals of arrays and objects, static names of any kind, `#private` and quoted fields.
declare const defaults81: object;
declare function getKey81(): string;
export class Literals81 {
	['items']: number[];
	[-1]: string;
	options: object;
	copy: object;
	'': number[];
	constructor(items: number[]) {
		this.items = [];
		this[-1] = 'negative';
		this.options = { nested: [-1, { pattern: /item/u }], ['__proto__']: null };
		this.copy = { ...defaults81 };
		this[``] = [];
		use81(items);
	}
}
declare function use81(value: unknown): void;
export class Private81 {
	#items: number[];
	constructor() {
		this.#items = [];
		(this as any)['#items'] = [];
	}
	read() { return this.#items; }
}
export class Kept81 {
	items: number[] | string[];
	computed: object;
	getter: object;
	constructor() {
		this.items = [1];
		this.items.push(2);
		this.computed = { [getKey81()]: true };
		this.getter = { get enabled() { return true; } };
	}
}
export class Snapshot81 {
	items: number[] = [/* keep */ 1];
	snapshot = this.items;
	constructor() {
		this.items = [];
	}
}
export class Asserted81 {
	items;
	constructor() {
		this.items = [1, 2] as const;
	}
}
