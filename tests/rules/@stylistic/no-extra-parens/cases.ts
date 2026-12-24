/* global foo */
declare let a: any, b: any, c: any, d: any;
declare function call(...args: unknown[]): any;
export const v1 = (a);
export const v2 = (a + b) * c;
export const v3 = ((a + b)) * c;
export const v4 = (a * b) + c;
export const v5 = (a as number) + 1;
export const v6 = (a as number) + (b as number);
export const v7 = (a!) + 1;
export const v8 = (<number>a) + 1;
export const v9 = (a satisfies unknown);
export const v10 = [(a), (b as any), ((c))];
export const v11 = { x: (a), y: ((b)), [(c)]: 1 };
call((a), (b, c), (a = b));
new (call())();
new (a.b)();
new (a().b)();
(call)();
((a as any))();
(function () {})();
(function () {}());
((function () {})());
(() => 1)();
(a?.b)();
(a?.b)?.();
a = (b);
a = (b = c);
(a) = b;
a = (function () {});
export const arrow = () => (a);
export const arrow2 = () => ({ a });
export const arrow3 = () => (a ? b : c);
export const arrow4 = () => (a as any);
export const arrow5 = () => (a = b);
export function ret() { return (a); }
export function ret2() { return (a = b); }
export function ret3() {
  return (
    a
  );
}
export function ret4() { return (/re/); }
export function* gen() { yield (a); yield (a, b); yield ((a)); yield* (a); }
export async function aw() { await (a); await (a as Promise<void>); await (a + b); }
typeof (a);
void (a + b);
!(a as boolean);
(a)++;
++(a);
(a)!++;
throw (a);
if ((a)) {}
if ((a = b)) {}
while ((a)) {}
do {} while ((a));
switch ((a)) { case (b): break; case (c as any): break; }
for ((a) in b) {}
for (a in (b)) {}
for ((a) of b) {}
for (a of (b)) {}
for (a of (b as any)) {}
for ((a); (b); (c)) {}
for ((a in b); ;) {}
for ((a) in (b as any)) {}
for (let i = (a in b) ? 1 : 2; ;) { break; }
for ((function () { return a in b; }); ;) { break; }
(a ? b : c) ? d : a;
a ? (b) : (c);
a ? (b as any) : c;
(a as any) ? b : c;
a ? b : (c as any);
(a || b) ? c : d;
((a, b));
(a, b);
a, (b);
`${(a)}`;
export const spread = [...(a)];
export const spread2 = { ...(a ? b : c) };
export const spread3 = [...(a as any[])];
(a.b);
(a).b;
(a()).b;
(a as any).b;
a[(b)];
a[(b as any)];
(new Date()).getTime();
(new Date).getTime();
(a?.b)!.c;
(1).toString();
(1.5).toString();
(/re/).test('x');
(a?.b)?.c;
('use strict');
export class K extends (a) {}
export class L extends (a as any) {}
export class M extends (a, b) {}
export class N {
  [(a)] = (b);
  [(c)]() {}
  accessor [(d)] = 1;
}
export const { x = (a) } = b;
export const [y = (a)] = b;
[(a)] = b;
({ z: (a) } = b);
[...(a)] = b;
export function params(p = (a)) { return p; }
type T1 = (string);
type T2 = (string | number)[];
type T3 = (string)[];
type T4 = ((string | number))[];
type T5 = (A & B) | C;
type T6 = (A | B) | C;
type T7 = (A) | B;
type T8 = ((A | B)) & C;
type A = string;
type B = number;
type C = boolean;
export const typed: (string) = 'x';
enum E { X = (1), Y = (1 + 2) }
export type { T1, T2, T3, T4, T5, T6, T7, T8 };
export { E };
import((a));
import((a, b));
import(((a, b)));
(async function () {});
(class {});
(function () {});
(let);
const obj = ({ a });
export { obj };
export default (a);
label: (a);
/** @type {number} */ (a);
const jsdoc = /** @type {number} */ (a);
const jsdoc2 = /** @type {number} */ ((a));
const notjsdoc = /* @type {number} */ (a);
const comment = /* keep */ (a);
export { jsdoc, jsdoc2, notjsdoc, comment };
a = (async () => 1);
a ||= (function () {});
a = (class {});
a = (class X {});
(a.call)();
(function () {}).call(a);
(function () {}.call)(a);
(a + b) ** c;
(-a) ** b;
(await a) ** b;
a ** (b ** c);
(a ** b) ** c;
(a && b) ?? c;
a ?? (b || c);
(a) ?? b;
a + (b * c);
a * (b + c);
a - (b - c);
(a - b) - c;
export function ret5() {
  return (
    a + b
  ) * c;
}
export function ret6() {
  return (a
    + b);
}
a = (b, c);
(a, b) ? c : d;
a ? (b, c) : d;
(typeof a)[b];
(a++)[b];
a = +(+b);
a = - (-b);
a = typeof(b);
a = void(0);
a = (b)in c;
// Without their parentheses TypeScript parses these statements as declarations: veslint keeps them
// (@stylistic removes them, and the code no longer parses).
declare const type: unknown, namespace: unknown, module: unknown, global: unknown, using: unknown;
(type satisfies unknown);
(type) as unknown;
(namespace as unknown);
(module satisfies unknown);
(global as unknown);
(using as unknown);
// These are still expressions without them.
(type);
(namespace).valueOf();
(module)['exports'];
// TypeScript reads `infer M[]` as `infer (M[])`: since 6.1 @stylistic keeps these parentheses, as
// veslint does.
type ElementOf<T> = T extends (infer M)[] ? M : never;
type FirstOf<T> = T extends (infer M)['first'] ? M : never;
// These may go.
type Inner<T> = T extends Array<(infer M)> ? M : never;
type KeysOf<T> = (keyof T)[];
// 6.1: `infer` with a constraint.
type Constrained<T> = T extends ((infer M extends string)) ? M : never;
type ConstrainedArray<T> = T extends (infer M extends string)[] ? M : never;
type ConstrainedUnion<T> = T extends (infer M extends string) | number ? M : never;
type InferUnion<T> = T extends (infer M) | number ? M : never;
// Instantiation expressions: what follows the parenthesis decides.
declare function make<T>(value?: T): any;
declare let other: any;
export const i1 = (make<string>);
export const i2 = ((make<string>));
export const i3 = (make<string>)();
export const i4 = (make<string>)(1);
export const i5 = (make<string>).name;
export const i6 = (make<string>)?.name;
export const i7 = (make<string>)?.(1);
export const i8 = (make<string>)?.['name'];
export const i9 = (make<string>)['name'];
export const i10 = (make<string>) + other;
export const i11 = (make<string>) - other;
export const i12 = (make<string>) < other;
export const i13 = (make<string>) > other;
export const i14 = (make<string>) >= other;
export const i15 = (make<string>) * other;
export const i16 = (make<string>) || other;
export const i17 = (make<string>) as any;
export const i18 = (make<string>) in other;
export const i19 = (make<string>)!;
export const i20 = (make<string>)`text`;
export const i21 = new (make<string>)();
export const i22 = new (make<string>);
export const i23 = [(make<string>), (make<string>)];
export const i24 = { a: (make<string>) };
export const i25 = other ? (make<string>) : (make<number>);
make((make<string>));
i1 === (make<string>);
export const i26 = (make<string>)
(other);
for (const value of (make<string>)) make(value);
export const i27 = ((make<string>))();
export const i28 = ((make<string>)).name;
// The line break after `return`, `throw` and `yield`.
export function returns(a: any, b: any) {
	if (a) return (
		a
	);
	if (b) return (a
		+ b);
	if (a === 1) return (
		// comment
		a
	);
	if (a === 2) return (
		(a)
	);
	if (a === 3) return (((
		a)));
	if (a === 4) return (
		a
	) + b;
	if (a === 5) return (
		a
	).name;
	if (a === 6) return (
		a, b
	);
	if (a === 7) return (a) + (
		b
	);
	if (a === 8) return (
		a && b
	) || b;
	if (a === 9) return /* comment */ (
		a
	);
	if (a === 10) return ( /* comment
		*/ a);
	return (a);
}
export function throws(a: any) {
	if (a) throw (
		a
	);
	if (a === 1) throw ((
		a
	));
	if (a === 2) throw (
		a
	).name;
	throw (a);
}
export function* yields(a: any): any {
	yield (
		a
	);
	yield ((
		a
	));
	yield (
		a
	).name;
	yield* (
		a
	);
	const x = yield (a);
	return x;
}
// A leading `|` or `&` in the parentheses.
type Lead1 = 'a' | (| 'b' | 'c');
type Lead2 = | (| 'a' | 'b') | 'c';
type Lead3 = A1 & (& B1 & C1);
type Lead4 = 'a' | (
	| 'b'
	| 'c'
);
type Lead5 = 'a' | (/* comment */ | 'b' | 'c');
type Lead6 = 'a' | (| /* comment */ 'b' | 'c');
type Lead7 = 'a' | (& B1 & C1);
type Lead8 = 'a' | ((| 'b' | 'c'));
type Lead9 = (| 'a' | 'b');
type A1 = { a: 1 };
type B1 = { b: 1 };
type C1 = { c: 1 };
// import.defer: its first parenthesis is the one of the call.
export const lazy1 = import(('node:fs'));
export const lazy2 = import((String('node:fs')), {});
export const lazy3 = import.defer(('node:fs'));
export const lazy4 = import.defer('node:fs');
export type { Constrained, ConstrainedArray, ConstrainedUnion, InferUnion };
export type { Lead1, Lead2, Lead3, Lead4, Lead5, Lead6, Lead7, Lead8, Lead9 };
