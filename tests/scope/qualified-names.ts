// The left of a qualified name of a type only names an import, an enum or a module.
import A, { type B } from 'm';
import C = require('c');
class A1 { x = 1; }
enum E { M }
namespace N { export type T = string; export namespace O { export type U = string } }
type Alias = { a: string };
interface I { a: string }
function outer<A, B, E, N, Alias>(a: A.X, b: B.X, e: E.M, n: N.O.U, alias: Alias.a) {
  type A1 = string;
  let local: A1.x;
  class C {}
  let c: C.D;
  return [a, b, e, n, alias, local, c];
}
class Foo<A, N> implements A.Bar, N.T {}
interface Bar<A> extends A.Bar, I.a {}
let missing: Missing.X, promise: Promise.X, query: typeof A1.x, own: A, both: Array.X<A.X>;
declare namespace N { type V = N.T }
export { outer, Foo, missing, promise, query, own, both, C, Bar };
