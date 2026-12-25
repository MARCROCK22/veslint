/* Comments and Unicode: ñ 😀 */
export {};
declare const other: any;
function run(value = 'ñ 😀', count = 1) { return value + count; }
run('ñ 😀', 1); run('a', 1); run('ñ 😀', 2); run('ñ 😀'); run('ñ 😀', 1, ); run('ñ 😀', (1)); run('ñ 😀', /* a */ 1); run((/* b */ 'ñ 😀'), 1); run('ñ 😀', 1 as number); run('ñ 😀', 1, 2 as never);
run?.('ñ 😀'); run!('ñ 😀'); (run as any)('ñ 😀'); (<any>run)('ñ 😀'); (run)('ñ 😀'); new (run as any)('ñ 😀'); run(...other); run('ñ 😀', ...other);
const primitives = (a = null, b = true, c = -1, d = 10n, e = `t`, f = +2, g = -0) => [a, b, c, d, e, f, g];
primitives(null, true, -1, 10n, 't', 2, -0); primitives(null, true, -1, 10n, 't', 2, 0); primitives(null as any, false, -1, 10n, `t`, 2, -0);
const regexp = (a = /a/, b = undefined) => [a, b]; regexp(/a/, undefined);
let changed = (a = 1) => a; changed(1); changed = other; let kept = (a = 1) => a; kept(1); var kept2 = (a = 1) => a; kept2(1);
const options = ({ a = 1, 'b': c = 2, 3: d = 3, e: { f } = { f: 1 }, ...rest }: any = {}) => [a, c, d, f, rest];
options({ a: 1, b: 2, 3: 3, e: 1 }); options({ a: 1, b: 2 }); options({ 'a': 1 }); options({ /* a */ a: 1, z: 2 }); options({ a: /* a */ 1 }); options({ ['a']: 1 }); options({ a: 1, a: 1 }); options({ a() {}, b: 2 }); options({ ...other, a: 1 }); options(({ a: 1 })); options({ a: 1 } as any); options({ a: 1 }!);
const several = (first: number, { a = 1 }: { a?: number } = {}, last = 2) => [first, a, last];
several(1, { a: 1 }, 2); several(1, { a: 1, }, 2); several(1, { a: 1 }, ...other); several(...other, { a: 1 }); several(1, { a: 1 }, 2,);
function uses(a = 1) { return arguments; } uses(1); function uses2(a = 1, b = () => arguments) { return b; } uses2(1);
function overloaded(a?: number): void; function overloaded(a = 1) {} overloaded(1);
declare function declared(a?: number): void; declared(1);
class Klass { static make(a = 1) { return a; } constructor(a = 1) { a; } } Klass.make(1); new Klass(1);
function generic<T>(a: T, b = 1, c: T | number = 1, { d = 1, e = 2 }: { d?: T | number; e?: number }) { return [a, b, c, d, e]; } generic('a', 1, 1, { d: 1, e: 2 });
type Alias<T> = { d?: T | number; e?: number; 'f-g'?: number }; function aliased<T>({ d = 1, e = 2, 'f-g': f = 3 }: Alias<T>) { return [d, e, f]; } aliased({ d: 1, e: 2, 'f-g': 3 });
type Indexed<T> = { [key: string]: T | number | undefined; e?: number }; function indexed<T>({ e = 2 }: Indexed<T>) { return e; } indexed({ e: 2 });
type Named<T> = { T?: 'T' | "typeof"; e?: { T: number } | number }; function named<T>({ T = 'T', e = 1 }: Named<T>) { return [T, e]; } named({ T: 'T', e: 1 });
function withThis(this: void, a = 1) { return a; } withThis(1);
function required(a = 1, b: number) { return a + b; } required(1, 2); (function iife(a = 1) { if (!a) iife(1); })();
function 名前(値 = 'é') { return 値; } 名前('é'); 名前('\u00e9'); 名前('e\u0301');
function reads({ a = 1 }) { return a; } reads({ get a() { return 1; } }); reads({ a: 1 }); { const run = (value = 2) => value; run(2 as 2, 'ñ 😀' as never); }
run('ñ 😀', run('ñ 😀', 1)); several(1, { a: several(1, { a: 1 }) as any });
// the cases of the plugin's tests with a linter of their own
{ function run({one = true, two = true, three = true}) {} run({one: /* keep */ true, two: true, three: true}); }
{ const run = function inner(value = true) { if (!value) { return inner(true); } return value; }; run(false); }
{ function run(value = true, {unit = "px", ...rest} = {}, last = 0) { return [value, unit, rest, last]; } JSON.stringify(run(true, {unit: "px", other: 2}, 0)); }
{ function run(flag = true, {unit = "px", ...options}, ...rest) { return JSON.stringify([flag, unit, options, rest]); } run(true, {unit: "px", other: 1}, ...[2, 3]); }
{ function run(value = true) { return value; } run(true); run(undefined); run(); }
{ function run(value = true, {unit = "px"} = {}, next = [value, unit]) { return next; } JSON.stringify([run(true), run(true, {unit: "px"})]); }
{ function run(value = true) { return value; } globalThis.run = value => value; run(true); }
