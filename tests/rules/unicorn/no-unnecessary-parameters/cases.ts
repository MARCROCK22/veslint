/* Comments and Unicode: ñ 😀 */
export {};
function same(名前: string) { return 名前 + '!'; }
same('ñ'); same('ñ');
function differs(a: string) { return a; }
differs('a'); differs('b');
function once(a: string) { return a; }
once('a');
function byDefault(a: number, b = 2) { return a + b; }
byDefault(1); byDefault(2, 2);
function never(a: number, b?: number) { return [a, b, { b }]; }
never(1); never(2, undefined); never(3, void 0);
function middle(a: number, b: string, c: number) { return `${a}${b}${c}`; }
middle(1, 'b', 2); middle(2, 'b', 3);
function commented(a: number, /* ñ */ b: string) { return a + b; }
commented(1, 'b'); commented(2, 'b');
function commented2(a: number, b: string) { return a + b; }
commented2(1, 'b'); commented2(2, /* 😀 */ 'b');
const arrow = (a: number) => a * 2; arrow(-1); arrow(-1);
const bare: (a: any) => any = a => a; bare(1); bare(1);
const { constant } = { constant: 1 }; const outer = 1;
function binding(a: number) { return a; } binding(outer); binding(outer);
function binding2(a: number) { const outer = 2; return a + outer; } binding2(outer); binding2(outer);
function binding3(a: number) { return a; } binding3(constant); binding3(constant);
function binding4(a: typeof later) { return a; } binding4(later); binding4(later); const later = 1;
function local(a: number, b = a) { return b; } local(1); local(2);
function local2(a: number, b = a) {
	'use strict';
	b++; return b;
}
local2(1); local2(2);
const local3 = (a: number, b = a) => (a + b); local3(1); local3(2);
function local4(a: number, b = a) { /* ñ */ return b; } local4(1); local4(2);
function options({ a, b = 1, ...c }: { a: number; b?: number; c?: number }) { return [a, b, c]; } options({ a: 1 }); options({ a: 1, b: 1 });
function options2({ a, 'b': c }: { a?: number; b?: number } = {}) { return [a, c]; } options2(); options2({ b: undefined });
function options3({ toString }: any) { return toString; } options3({}); options3({});
function recursive(a: number, b: string): string { return a ? recursive(a - 1, b) : b; } recursive(1, 'b'); recursive(2, 'b');
function writes(a: number) { a = 2; return a; } writes(1); writes(1);
function uses(a: number) { return arguments; } uses(1); uses(1);
function spread(a: number, b: number) { return a + b; } spread(...[1, 2] as const); spread(1, 2);
function deletes(a: any) { delete a; return 1; } deletes(1); deletes(1);
function deletes2(a: any) { delete a.b; return 1; } deletes2(1); deletes2(1);
function member(a: number, b: string) { return a.toFixed() + b.length; } member(1, 'ñ'); member(1, 'ñ');
function directive(a: string) { a; [a].length; return new (a as any)(); } directive('use'); directive('use');
function typed(a: string): typeof a { return a; } typed('a'); typed('a');
function dependent(a: number, b = a + 1) { return a + b; } dependent(1, 2); dependent(1, 3);
function withThis(this: void, a: number) { return a; } withThis(1); withThis(1);
function predicate(value: unknown): value is string { return typeof value === 'string'; } predicate(1); predicate(1);
function asserts(value: unknown, extra: number): asserts value { if (!value) throw extra; } asserts(1, 2); asserts(1, 2);
const inferred = (value: string | null) => value !== null; inferred('a'); inferred('a');
function inferred2(this: void, value: string | null) { return value !== null; } inferred2('a'); inferred2('a');
type Guard = (item: unknown, other: number) => item is string;
const contextual: Guard = (value, other): value is string => typeof value === 'string' && other > 0; contextual(1, 2); contextual(1, 2);
const contextual2 = ((value: unknown, other: number) => typeof value === 'string' && other > 0) as Guard; contextual2(1, 2); contextual2(1, 2);
class Klass { #method(a: number, b: string) { return a + b; } run() { return this.#method(1, 'b') + this.#method(2, 'b'); } static #make(a: number) { return a; } static all() { return Klass.#make(1) + Klass.#make(1); } } new Klass().run();
class Base { constructor(public a: number, b: number) { b; } } new Base(1, 2); new Base(1, 2);
function regexp(a: RegExp) { return a; } regexp(/a/); regexp(/a/);
function nullish(a: null, b: bigint, c: boolean) { return [a, b, c]; } nullish(null, 1n, true); nullish(null, 1n, true);
function zeros(a: number, b: number) { return a + b; } zeros(0, NaN); zeros(-0, NaN);
function templates(a: string) { return a; } templates(`a`); templates('a');
function globals(a: any) { return a; } globals(Array); globals(Array);
function klass(a: any) { return new a(); } klass(Klass); klass(Klass);
function template(a: string, b: string) { return a + b; } template('a', 'b',); template('c', 'b',);
export function exported(a: number) { return a; } exported(1); exported(1);
const object = { method(a: number) { return a; } }; object.method(1); object.method(1);
switch (outer as number) { case 1: const inCase = 1; case 2: const inner = (a: number) => a; inner(inCase); inner(inCase); }
function asserted(a: any) { return (a as any).b + a!; } asserted(1 as any); asserted(<any>1);
