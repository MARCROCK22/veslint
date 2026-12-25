declare const a: number[];
declare let v: number;
declare function f(...args: unknown[]): void;
// Reported: noMagic.
f(42);
f(-1, +2, -0x1f, 1e3, .5, 0b11, 0o7, 1_000, 10n, -10n);
v = 3;
v += 4;
const sum = 1 + 2;
a[5];
a[-1];
const obj = { x: 5, y: [6] };
const nested = { a: { b: 7 } };
class K {
  p = 8;
  readonly r = 9;
  static s = -10;
  m(x = 11) {
    return x * 12;
  }
}
function g(x = 13): void {}
enum E {
  A = 14,
  B = -15,
}
type T1 = 16;
type T2 = 17 | -18;
type T3 = { a: 19 };
type T4 = [20];
let t5: 21;
type T6 = T3[22];
type T7 = (23 | 24) & 25;
type T8 = 1 | (26 | 27);
interface I {
  x: 28;
}
// Not reported.
const c1 = 100;
let c2 = 101;
var c3 = 102;
const c4 = { x: 103 };
v = 0 ? 1 : 0;
parseInt('10', 16);
Number.parseInt('10', 8);
f(parseInt('1', 2));
const o2 = { k: 104 };
const { d = 105 } = { d: undefined as number | undefined };
namespace Options {
// Not reported.
enum E {
  A = 1,
  B = -2,
  C = +3,
}
type T1 = 4;
type T2 = 5 | -6;
type T3 = 1 | (2 | 3);
type T4 = { x: 1 }[7];
type T5 = [1, 2][0 | 1];
type T6 = T5[(8 | 9) & 10];
class K {
  readonly r = 11;
  private readonly s = -12;
  static readonly t = +13;
}
a[0];
a[1.0];
a[0x10];
a[-0];
a[0n];
a[4294967294];
// Reported.
let t7: 14;
type T8 = { x: 15 };
type T9 = Array<16>;
class L {
  p = 17;
}
a[-1];
a[1.5];
a[4294967295];
a[-1n];
a[4294967295n];
a[1e21];
}

namespace More {
  // Every parent the rule asks for.
  enum Signs { A = -1, B = +2, C = ~3, D = 1 + 4, E = (5), 'f' = 6n as any }
  class Fields {
    a = 1; b = -2; c = 3 as number; d = (4); static e = 5; readonly f = 6; readonly g = -7; readonly h = 8 + 1;
    accessor i = 9; readonly accessor j = 10; [11] = 12; 13() {} #k = 14; declare readonly l = 15; private readonly m = [16];
    static readonly n = { a: 17 }; readonly o: 18 = 18;
  }
  function defaults(a = 1, b = -2, { c = 3, d: { e = 4 } = { e: 5 } } = {}, [g = 6] = [7]) { return [a, b, c, e, g]; }
  let assigned, other: any;
  assigned = 8;
  other.member = 9;
  other['member'] = -10;
  other[11] = 12;
  assigned += 13;
  [assigned = 14] = [];
  ({ assigned = 15 } = {} as any);
  let withLet = 16, negative = -17, wrapped = 18 as number, parens = (19);
  var withVar = 20n;
  const withConst = 21, sum = 22 + 23;
  using resource = 24 as any;
  type Alias = 25; type Union = 26 | -27 | 28n; type Nested = (29 | (30 | 31))[]; type Conditional = 32 extends 33 ? 34 : 35;
  type Indexed = Union[36]; type Indexed2 = Alias[-37]; type Indexed3 = Alias[38 | 39]; type Indexed4 = Alias[(40)]; type Indexed5 = Alias[string & 41];
  type Tuple = [42, ...43[]]; type Mapped = { [K in 44]: 45 }; type Template = `${46}`; type Fn = (a: 47) => 48;
  let annotated: 49 | 50;
  function generic<T extends 51 = 52>(this: 53, a?: 54): a is 55 { return a as 56 as any; }
  other = [57, , 58]; other = other ? 59 : -60; other = `${61}`; other = <62>63; other = 64!; other = 65 satisfies number;
  parseInt('1', 66); parseInt(67 as any, 68, 69); parseInt?.('1', 70); Number['parseInt']('1', 71); Number.parseInt('1', -72); window.parseInt('1', 73); Number?.parseInt('1', 74);
  other[75]; other[-76]; other[77.5]; other[78n]; other[0xAB]; other[5e0]; other['79']; other?.[80]; other[81 as any]; other[4294967294]; other[4294967295]; other[-0]; other[-0n]; other[+1];
  - -82; -(83); +84; !85; ~86; typeof 87; -88n;
  switch (other) { case 89: break; case -90: }
  for (let i = 91; i < 92; i += 93) { other = i; }
  label: while (94) { break label; }
  other = { 95: 96, a: 97, [98]: -99, b() { return 100; }, get 101() { return 102; } };
  export const exported = 103;
  throw 104;
}
export default 105;
