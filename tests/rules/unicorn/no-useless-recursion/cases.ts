/* Comments and Unicode: ñ 😀 */
function count(n: number): number { if (n === 0) { return 0; } return count(n - 1); }
const named = function inner(n: number): number { return inner /* a */ (n - 1); };
const other = function inner(n: number): number { return other(n - 1); };
const arrow = (n: number): number => { return arrow(n - 1); };
async function later(n: number): Promise<number> { return later(n - 1); }
function* generated(n: number): Generator<number> { return generated(n - 1); }
function trying(n: number): number { try { return trying(n - 1); } catch { return trying(n); } finally { trying(0); } }
function around(n: number): number { try { [1].map(function inside(m: number): number { return inside(m); }); } catch {} return around(n); }
function using1(n: number): number { using a = null; return using1(n - 1); }
function using2(n: number): number { { using a = null; } return using2(n - 1); }
function using3(n: number): number { for (using a of []) { return using3(n); } return 1; }
function using4(n: number): number { for (using a = null; ;) { return using4(n); } }
function using5(n: number): number { if (n) { return using5(n); } using a = null; return 1; }
async function using6(n: number): Promise<number> { await using a = null; if (n) { return using6(n); } return 1; }
function using7(n: number): number { switch (n) { case 1: using a = null; return using7(n); } return 1; }
function shadow(shadow: (n: number) => number): number { return shadow(1); }
function shadow2(): unknown { const shadow2 = () => 1; return shadow2(); }
function optional(n: number): number { return optional?.(n); }
function wrapped(n: number): number { return wrapped(n)!; }
function wrapped2(n: number): number { return (wrapped2 as any)(n); }
function parens(n: number): number { return (parens(n)); }
function added(n: number): number { return 1 + added(n); }
function nested(n: number): unknown { return () => { return nested(n); }; }
class A { method(): number { return this.method(); } static make(): A { return A.make(); } }
function overloaded(a: string): string;
function overloaded(a: number): number;
function overloaded(a: any): any { return overloaded(a); }
export default function 名前(n: number): number { return 名前(n); }
export { named, other, later, generated, trying, around, using1, using2, using3, using4, using5, using6, using7, shadow, shadow2, optional, wrapped, wrapped2, parens, added, nested, A, count };
function generic<T>(value: T): T { return generic<T>(value); }
generic(1);
