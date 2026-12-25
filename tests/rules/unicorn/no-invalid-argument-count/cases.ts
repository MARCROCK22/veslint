/* Comments and Unicode: ñ 😀 */
declare const args: any[], fn: any;
parseInt('1'); parseInt('1', 2, 3); parseInt(); (globalThis as any).parseInt('1', 2, 3); globalThis.parseInt!('1', 2, 3); window.self.parseInt('1', 2, 3);
Math.abs(); Math.abs(1, 2); Math?.abs(1, 2); Math['abs'](1, 2); Math.max();
new Date(1, 2, 3, 4, 5, 6, 7, 8); new Map([], 1); new Map(); Array.from(); Array.from([], String, 1, 2);
createImageBitmap(fn); createImageBitmap(fn, 1, 2, 3); createImageBitmap(...args); createImageBitmap(1, 2, 3, 4, 5, 6, 7, ...args);
parseInt(...args); parseInt(1, 2, 3, ...args); setTimeout(); setTimeout(...args); JSON.parse(); JSON.parse('1', fn, /* ñ */ '😀');
function none() {} none(); none(1); none(...args); none(1, ...args);
function one(a: number) { return a; } one(); one(1); one(1, 2); (one as any)(1, 2); (one as (a: number, b?: number) => void)(1, 2); (one as typeof one)(1, 2);
function rest(a: number, ...b: number[]) {} rest(1, 2, 3);
function uses(a: number) { return arguments; } uses(1, 2);
function deep(a: number) { return () => arguments; } deep(1, 2);
function inner(a: number) { function own() { return arguments; } own(1); } inner(1, 2);
function writes(a: number) { (arguments as any) = 1; } writes(1, 2);
function withThis(this: void, a: number) {} withThis(1); withThis(1, 2);
function overloaded(a: number): void; function overloaded(a: number, b: number): void; function overloaded(...a: any[]) {} overloaded(1, 2, 3);
const arrow = (a: number) => a; arrow(1, 2); arrow?.(1, 2); arrow!(1, 2); new (arrow as any)(1, 2);
const typed: (a: number, b: number) => void = a => {}; typed(1, 2); typed(1, 2, 3);
const named: typeof one = a => 1; named(1, 2);
const asserted = ((a: number) => a) as (a: number, b: number) => number; asserted(1, 2); asserted(1, 2, 3);
const satisfied = ((a: number) => a) satisfies (a: number, b: number) => number; satisfied(1, 2);
let changed = (a: number) => a; changed = fn; changed(1, 2);
let kept = (a: number) => a; kept(1, 2);
(function (a: number) {})(1, 2); ((a: number) => a)(1); (() => {})(1);
{ const parseInt = (a: string, b: number, c: number) => a; parseInt('1', 2, 3); parseInt('1', 2, 3, 4); }
class Klass { constructor(a: number) {} method(a: number) { this.method(1, 2); } } new Klass(1, 2);
one(one(1, 2), one(3, 4)); 名前(1); function 名前() {}
Object.is(1); Object.is(1, 2, 3); new Promise(); Promise.resolve(1, 2); String.raw(); Symbol('a', 'b'); new Error('a', {}, 1, 2);
export {};
