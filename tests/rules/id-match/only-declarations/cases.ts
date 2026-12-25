/* global x, Known */
import foo, { x, a as b, x as renamed, fine as x2, 'x' as y } from 'module';
import * as z from 'module';
import type { t } from 'types';
import q = require('required');
import r = z.x;
import json from './data.json' with { type: 'json', foo: 'x' };
export { x, a as foo, foo as bar } from './again';
export * as foo from './all';
export { x as default, z as x };

const a = 1, foo = 2, long_name_of_a_variable = 3, { x, foo: bar, bar: foo, c = 1, d: e = x, f: { g }, ...h } = foo, [i, , j = foo, ...k] = x;
let undeclared = x + Known;
({ x, foo: bar, bar: foo, x = 1, foo: bar.x, bar: foo.y } = foo);
[x, foo.x, x = foo, ...foo] = x;
function x(foo: number, { x }: any, [y]: any, z = x, ...foo) { return foo; }
function foo(this: Window, x: string): asserts x is string;
function foo(x: any) { arguments; }
declare function x(foo: number): x;
const fn = function foo(x) { return foo(x); }, arrow = x => x, arrow2 = async (foo) => { await foo; };
try { x; } catch (foo) { x(foo); }
try { x; } catch { new foo(x); }
for (const x of foo) x;
for (x in foo) foo.x = x;
x: for (;;) { break x; }

foo.x; foo.x(); x.foo = 1; foo.x.bar = foo; foo.bar = foo.x; foo[x] = x; foo[x]; foo?.x; foo?.x.y; foo.x++; delete foo.x; (foo.x as any) = 1; foo.x! = 1;
x.y = x ? foo : x; x += foo; foo = foo.foo; foo.foo = foo; undeclaredObject.foo = x; undeclaredObject.x.foo = undeclaredObject.foo;
({ key: foo.x } = foo); ({ key: foo.x = 1 } = foo); ({ ...foo.x } = foo); for (foo.x of x); for ({ key: foo.x } of x);
const object = { x, foo: 1, bar: foo, x: x, 'x': 1, [x]: foo, x() {}, get foo() { return x; }, set foo(x) {}, async *y() {}, ...foo, a: { x: { foo } } };
const nested = (a = x, b = { x: foo }) => ({ x: a });

class x extends foo implements x<foo> {
	x = foo;
	static foo = 1;
	declare y: x;
	#x = 1;
	accessor x = 1;
	[foo] = 1;
	constructor(private x: number, public readonly foo = x, y?: string) { super(x); this.x = this.#x; this.#x = foo; #x in this; }
	x(foo: number) { return foo; }
	#foo() { return this.#foo(); }
	get x() { return 1; }
	set x(foo) {}
	m(x: string): void;
	m(x: any) {}
	static { const x = 1; x; }
}
abstract class foo { abstract x: number; abstract foo(x: number): void; abstract accessor y: number; }
const klass = class x {};
@foo class Decorated { @x() x = 1; method(@foo x: number) {} @z.foo y; }

interface x<foo> extends foo { x: foo; foo(x: number): void; (x: string): void; new (foo: string): void; [x: string]: any; get y(): x }
type foo<x extends foo = x> = x | typeof foo | z.x | { x: foo };
type Mapped = { [x in keyof foo]: x };
type Fn = (x: foo, ...foo: any[]) => x is string;
type Conditional<T> = T extends (infer x)[] ? x : foo;
type Tuple = [x: string, foo?: number];
type Import = import('module').foo;
enum x { foo, 'x', y = foo }
namespace foo { export const x = 1; export namespace y {} }
namespace a.x.foo {}
declare global { var x: number; interface Window { foo: string } }
const as = x as foo, satisfied = x satisfies foo, angle = <foo>x, call = foo<x>, bang = x!, templ = foo`${x}`;
export default foo;
export = x;

import.meta.x; import.meta.foo = 1; new.target;
import('module', { with: { x: 'foo', foo } }); import('module', { with: { x: { foo: x } }, [x]: { foo: 1 } });
Promise.resolve(Array.from(x)); const Array = Promise, Known2 = Known; Symbol;

const ñ = 1, né = 2, né = 3, 名 = 4, 名前 = 5, 𠮷 = 6, 𠮷𠮷 = 7, 각 = 8, 각 = 9, கி = 10, क्ष = 11, a‍b = 12, a‌ = 13, \u{66}oo = 14, ﷺ = 15;
