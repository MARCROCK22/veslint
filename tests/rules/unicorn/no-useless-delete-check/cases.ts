export {};
declare const key: string;
declare const object: object;
declare const record: Record<string, number>;
declare function use(...values: unknown[]): any;
const map = new Map<any, any>();
const set = new Set<any>();
const weak = new WeakSet<object>();
const literal: any = {a: 1};
const list = [1, 2];

// Collections
if (map.has(key)) map.delete(key);
if (map.has(key)) { map.delete(key); }
if (map.has(key)) {
	map.delete(key)
}
if (set.has('é😀')) set.delete('é😀');
if (set.has(key)) set.delete('b');
if (set.has(`a`)) set.delete('a');
if (weak.has(object)) weak.delete(object);
if (set.has(use())) set.delete(use());
if (set.has(literal.a)) set.delete(literal.a);
if (set.has(new Date())) set.delete(new Date());
if (map.has(key)) map.delete(key); else use();
if (use()) use(); else if (map.has(key)) map.delete(key);
if (!map.has(key)) map.delete(key);
if (map.has(key) && use()) map.delete(key);
if (map.has(key)) set.delete(key);
if (map.has(key)) { /* comment */ map.delete(key); }
if (map.has(key)) map.delete(key); // after
if (map?.has(key)) map.delete(key);
if (map.has(key)) map.delete?.(key);
if (map['has'](key)) map.delete(key);
if (map!.has(key)) map.delete(key);
if (map.has(key)!) map.delete(key) as boolean;
if ((map as Map<any, any>).has(key)) (map.delete(key));
if (map.has(key)) (map satisfies Map<any, any>).delete(key);
if (map.has(key as string)) map.delete(key);
if (map.has(...([key] as const))) map.delete(key);
if (map.has(key)) void map.delete(key);
if (map.has(key)) return_();
function return_() {}
use()
if (map.has(key)) (map).delete(key)
use()
if (map.has(key)) (map as Map<any, any>).delete(key)

// More statements
if (map.has(key)) {
	map.delete(key);
	use(key);
}
if (map.has(key)) {
	map.delete(key);
	use(key);
} else {
	use();
}
if (use()) {} else if (map.has(key)) { map.delete(key); use(); }
if (map.has(key)) {
	// before
	map.delete(key);
	use(key);
}
if (map.has(key)) {
	map.delete(key); // after
	use(key);
}
if (map.has(key)) {
	map.delete(/* inside */ key);
	use(key);
}
if (map.has(/* inside */ key)) {
	map.delete(key);
	use(key);
}
if (map!.has(key)) {
	map.delete(key);
	use(key);
}
if (map.has(use())) {
	map.delete(use());
	use(key);
}
if (map.has(key)) {
	use(key);
	map.delete(key);
}
if (map.has(key)) {
	map.delete(key)
	;[1].map(use);
}

// Not for sure a collection
declare const declared: Map<string, number>;
if (declared.has(key)) declared.delete(key);
let mutable = new Map();
if (mutable.has(key)) mutable.delete(key);
const alias = map;
if (alias.has(key)) alias.delete(key);
const asserted = new Set([1]) as Set<number>;
if (asserted.has(1)) asserted.delete(1);
class Holder {
	map = new Map();
	run() {
		if (this.map.has(key)) this.map.delete(key);
	}
}
function local() {
	class Map { has(a: any) { return true; } delete(a: any) {} }
	const map = new Map();
	if (map.has(key)) map.delete(key);
}

// Objects
if (key in object) delete (object as any)[key];
if (key in literal) delete literal[key];
if ('a' in literal) delete literal.a;
if ('a' in literal) { delete literal['a']; }
if ('a' in literal) delete literal['b'];
if ('é😀' in literal) delete literal['é😀'];
if (1 in literal) delete literal['1'];
if (1n in (literal as any)) delete literal[1];
if (0 in list) delete list[0];
if ('0' in list) delete list[0];
if ('a' in record) delete record.a;
if (key in record) delete record[key];
if ('a' in literal) delete literal?.a;
if ('a' in literal) { delete literal.a; use(); }
if ('a' in literal) delete literal.a; else use();
if ('a' in literal) /* comment */ delete literal.a;
if (use() in literal) delete literal[use()];
if (!('a' in literal)) delete literal.a;
if (Object.hasOwn(literal, 'a')) delete literal.a;
if (literal.a) delete literal.a;
const objectKey = {toString: () => 'a'};
if (objectKey as any in literal) delete literal[objectKey as any];
const newKey = new String('a') as any;
if (newKey in literal) delete literal[newKey];
const callKey = use();
if (callKey in literal) delete literal[callKey];
const optionalCallKey = use?.();
if (optionalCallKey in literal) delete literal[optionalCallKey];
const symbolKey = Symbol('a');
if (symbolKey in literal) delete literal[symbolKey];
if (Symbol.iterator in literal) delete literal[Symbol.iterator];
const constantKey = 'a';
if (constantKey in literal) delete literal.a;
if ('a' in literal) delete literal[constantKey];
if (null as any in literal) delete literal['null'];
function named() {}
if ('a' in named) delete (named as any).a;
if ('a' in named) delete named.a;
const arrow: any = () => {};
if ('a' in arrow) delete arrow.a;
const classExpression: any = class { static a?: number };
if ('a' in classExpression) delete classExpression.a;
declare const functionTyped: (() => void) | (new () => Date);
if ('a' in functionTyped) delete (functionTyped as any).a;
function parameters(a: object, b: {c?: number}, d: object | null, e: (() => void) | object) {
	if ('c' in a) delete a.c;
	if ('c' in b) delete b.c;
	if ('c' in d) delete d.c;
	if ('c' in e) delete e.c;
	if (key in a) delete a[key];
	if (named in a) delete a[named];
	use()
	if (key in a) delete a[key]
}
class Private {
	#a?: number = 1;
	static run(other: Private) {
		if (#a in other) delete other['a' as never];
	}
}
