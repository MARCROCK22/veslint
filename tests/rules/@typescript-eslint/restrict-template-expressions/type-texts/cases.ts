// The texts TypeScript 7 writes otherwise than 6: `typeof f` for a function declaration with properties
// assigned at the top level of the file, `...` for a function expression that gives itself, the quotes and
// escapes of the literals, and the members of a spread in the order 6 finds them.
function assigned() {}
assigned.one = 1;
assigned.two = 'a';
export function exported(a: string): number { return a.length; }
exported['key'] = 1;
function nested() {}
function assigns() { nested.inner = 1; }
const arrow = () => {};
arrow.one = 1;
const expression = function () {};
expression.one = 1;
function chained() {}
const last = (chained.first = 1);
function twice() {}
twice.a = twice.b = 1;
function conditional() {}
if (last) conditional.one = 1;
namespace Space { export function inside() {} inside.one = 1; }
function merged() {}
namespace merged { export const x = 1; }
function plain(a?: 1) { return a; }
function overloaded(a: 1): 1;
function overloaded(a: 2): 2;
function overloaded(a: 1 | 2): 1 | 2 { return a; }
overloaded.one = 1;
export const functions = `${assigned} ${exported} ${nested} ${assigns} ${arrow} ${expression} ${chained} ${twice} ${conditional} ${Space.inside} ${merged} ${plain} ${overloaded} ${{ assigned, arrow }} ${[assigned]}`;

const base = { z: 1, y: 2, x: 3 };
const over = { a: 1, ...base, y: 'b', w: 1 };
const both = { ...base, ...{ m: 1, a: 2 } };
interface Parent { p: 1; q: 2 }
interface Child extends Parent { c: 3; p: 1 }
declare const child: Child;
const fromChild = { ...child, d: 1 };
class Klass { m = 1; static s = 1; n() {} get g() { return 1; } }
const instance = { ...new Klass(), b: 1 };
const statics = { ...Klass, b: 1 };
const optional = { ...({} as { b?: 1; a: 2 }), a: '', b: 2 };
const computed = { [last]: 1, b: 2, ['a']: 3, 1: 4, ...{ 0: 5 } };
function rest({ y, ...others }: typeof base, { c, ...more }: Child) { return `${others} ${more} ${y} ${c}`; }
function generic<T extends { t: 1 }>(value: T) { return `${{ ...value, a: 1, ...base }} ${{ a: 1, ...value }}`; }
type Mapped = { [K in keyof typeof over]: 1 };
type Inline = { a: { [K in keyof Child]: Child[K] }; b: { [K in keyof (typeof both)]?: string } };
declare const mapped: { m: Mapped; i: Inline };
declare const both2: Parent & { r: 1 };
declare const extended: { [K in keyof (Parent & { r: 1; a: 2 })]: 1 };
export const objects = `${base} ${over} ${both} ${fromChild} ${instance} ${statics} ${optional} ${computed} ${mapped} ${mapped.m} ${mapped.i} ${both2} ${extended} ${{ ...both2 }}`;
export { rest, generic };

function literal<T extends 'a' | "b", U extends ('é' | `é\`` | "it's")[] = []>(value: T, other?: U, text = null! as '\'' | '"' | '\u00e9') { return !value && !other && !text; }
const key = 'éa' as `é${string}`;
const tail = '1😀"' as `${number}😀"'\``;
const asserted = (a = {} as Missing, b = 'x' as 'b' | 'x' | 'a', c = <readonly ('z' | 'a')[]>[], d = { e: 1 as 2 | 1 }) => a ?? b ?? c ?? d;
const returned = () => 'x' as 'x' | 'a';
const members = { f: 1 as 3 | 1, g: () => null as Missing | null, h: [1 as 3 | 1], i(j = 1 as 3 | 1, k: 3 | 1 = 1) { return [j, k].length; } };
const pattern = ({ 'a': one, "b-c": two, d: { 'e': three } }: { a: 1; 'b-c': 2; d: { e: 3 } }, [four]: [4]) => [one, two, three, four].length;
const again = () => again;
const expressionAgain = function () { return { expressionAgain }; };
function declarationAgain() { return { declarationAgain }; }
namespace Inner { export const inner = () => inner; const local = () => [local]; void local; }
export const literals = `${literal} ${[key]} ${[tail]} ${asserted} ${returned} ${pattern} ${members} ${{ 'a-b': key, "c-d": 'é', 'é': 1 }} ${again} ${expressionAgain} ${declarationAgain} ${Inner.inner} ${[again]}`;
export const long = `${{ a: 'ééééééééééééééééééééééééééééééééééééééééééééééééééééééééééééé' as const, b: 'ééééééééééééééééééééééééééééééééééééééééééééééééééééééééééééé' as const, c: 'éééééééééééééééééééééééééééééééééééé' as const }}`;

// The text of a type without a place comes from the expression of a declaration, not from its annotation.
const nested = (a: { b: 1 }) => (b: { c: 1 }, c = 1 as 3 | 1, d = -1, e = `a${key}`, ...f: { g: 1 }[]) => [a, b, c, d, e, f].length;
const inner = () => <T extends 'k' | "j", U = 'é'>(a?: T, b = (c = 1 as 3 | 1) => c) => { return [a, b] as (T | U)[]; };
const nothing = (a = null, b = undefined, c = true, d = 10n, e = -10n, f = class { g = 1 }, g = [1], h = { i: 1 }) => [a, b, c, d, e, f, g, h].length;
const constants = [() => 'é' as const, () => (-1) as const, () => `a` as const, () => [1, 'é'] as const, () => ({ a: 1, 'b-c': [2] }) as const] as const;
const functionFirst = (a = () => 1 as 3 | 1, b = function <T>(this: T) { return 1 as 3 | 1; }, c: 1) => [a, b, c].length;
const blocks = { one() { return 1 as 3 | 1; }, two() { if (key) { return 1 as 3 | 1; } return 2; }, async three() { return 1 as 3 | 1; }, *four() { yield 1; return 1 as 3 | 1; } };
const wrapped = { a: () => (1 as 3 | 1), b: () => (1 as 3 | 1) satisfies number, c: () => ({ d: 1 as 3 | 1 }), d: Object.freeze(() => 1 as 3 | 1), get e() { return 1 as 3 | 1; } };
class Fields {
	a = 1 as 3 | 1;
	readonly b = 'é';
	c? = 2;
	d = () => 3 as 5 | 3;
	e? = 1 as 3 | 1;
	readonly f = `f${key}`;
	readonly g = null;
	h: () => 1 = () => 1;
	accessor i = 1 as 3 | 1;
	get j() { return 1 as 3 | 1; }
}
declare const fields: { [K in keyof Fields]: Fields[K] };
declare const partial: { [K in keyof Fields]?: Fields[K] };
namespace Spread {
	export const a = 1 as 3 | 1;
	export const b = () => 1 as 3 | 1;
	export function c() { return 1 as 3 | 1; }
	export const d = (e = 'é') => e;
	export const g = () => 1;
	g.h = 1;
	export let i = 'i';
	export const j = 'é';
}
const instantiated = <T,>() => (a = null as T | null, b: T) => [a, b] as (T | 1)[];
export const expressions = [
	`${nested} ${nested({ b: 1 })}`,
	`${inner} ${inner()}`,
	`${nothing}`,
	`${constants[0]} ${constants[1]} ${constants[2]} ${constants[3]} ${constants[4]} ${constants}`,
	`${functionFirst}`,
	`${blocks}`,
	`${blocks.one} ${blocks.two} ${blocks.three} ${blocks.four}`,
	`${wrapped}`,
	`${wrapped.a} ${wrapped.b} ${wrapped.c} ${wrapped.d}`,
	`${fields}`,
	`${partial}`,
	`${{ ...Spread }}`,
	`${{ ...new Fields() }}`,
	`${instantiated} ${instantiated<{ a: 1 }>()}`,
	`${[{ 'ñ': 1, id: 'a' }].filter} ${[{ 'ñ': 1, id: 'a' }].every} ${[{ 'ñ': 1, id: 'a' }].reduce}`,
];
