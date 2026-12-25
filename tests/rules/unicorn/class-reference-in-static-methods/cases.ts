// The name of the class and of the superclass become `this` and `super`.
class Base {
	static base = 1;
	static create() { return 1; }
}

class Foo extends Base {
	static value = 1;
	static #secret = 2;
	static items: Foo[] = [Foo.make()];
	static make(): Foo {
		const other: Foo = Foo.value as never;
		const list = [Foo, Foo.value, (Foo), (Foo).value, Foo!.value, (Foo as typeof Foo).value];
		const object = {Foo, key: Foo, [Foo.value]: Foo};
		const text = `${Foo.value}`;
		return list && object && text ? Foo.make() : other;
	}
	static arrow = () => Foo.value;
	static nested() {
		const arrow = () => () => Foo.value;
		function own() { return Foo.value; }
		const expression = function () { return Foo.value; };
		const literal = {method() { return Foo.value; }, get x() { return Foo.value; }};
		class Inner { static m() { return Foo.value; } x = Foo.value; }
		return [arrow, own, expression, literal, Inner];
	}
	static supers() {
		Base.create();
		(Base).create();
		Base?.create();
		Base!.create();
		Base.base = 2;
		Base.base++;
		delete (Base as any).base;
		[Base.base] = [1];
		({a: Base.base, ...Base.base} = {a: 1} as any);
		for (Base.base of [1]) {}
		return Base.base + Base['base'] + Base.base.toFixed().length;
	}
	static targets() {
		(Foo as any) = 1;
		Foo.value = 1;
		Foo.value++;
		({a: Foo.value} = {a: 1});
		new Foo();
		new Foo.prototype.constructor();
		(Foo as any)();
		(Foo as any)`text`;
		Foo.#secret;
		(Foo as typeof Foo).#secret;
		#secret in Foo;
		type A = Foo;
		type B = typeof Foo;
		type C = Foo.D.E;
		return Foo as unknown as A | B | C;
	}
	static shadowed(Foo: any, Base: any) { return Foo.value + Base.base; }
	static get getter() { return Foo.value; }
	static set setter(value: number) { Foo.value = value; }
	static async *generator() { yield Foo.value; }
	static ['computed' + Foo.name]() {}
	static defaults(a = Foo.value, {b = Foo} = {}) { return [a, b]; }
	static { Foo.value = 2; Base.create(); }
	method() { return Foo.value; }
	constructor() { super(); Foo.value; }
}
declare namespace Foo { namespace D { type E = 1; } }

const Named = class { static x = 1; static m() { return Named.x; } };
const Outer = class Inner extends Base { static m() { return [Outer.name, Inner.name, Base.base]; } };
let assigned: any;
assigned = class { static m() { return assigned.name; } };
export default class extends (Base) { static m() { return Base.create(); } }
abstract class Abstract { static x = 1; static m(this: typeof Abstract): void; static m() { Abstract.x; } abstract y(): void; }
class Mixin extends (Base as any)<string> { static m() { return Base.base; } }
class Decorated { static x = 1; @(Decorated.x as any) static m() { return Decorated.x; } }
