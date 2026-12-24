declare const a: any, b: any, c: any
let v: any
const r1 = a +
  b
const r2 = a
  + b
const r3 = a
  +
  b
const r4 = a + b
const r5 = a &&
  b ||
  c
const r6 = a
  && b
  || c
const r7
  = 1
const r8 =
  1
v = 
  1
v
  = 1
v +=
  1
v
  += 1
v ??=
  1
const r9 = a ?
  b :
  c
const r10 = a
  ? b
  : c
const r11 = a
  ? b :
  c
const r12 = a ? b
  : c
const r13 = a
  ?
  b
  :
  c
const r14 = a /* x */ +
  b
const r15 = a // x
  + b
const r16 = a +
  // x
  b
const r17 = a
  /* x */ + /* y */
  b
const r18 = (a
) + (
  b
)
const r19 = (
  a
) +
  b
const r20 = a
  in b
const r21 = a instanceof
  b
const r22 = a in
  b
const r23 = a++
  + b
const r24 = a +
  +b
const r25 = a ??
  b
const r26 = a
  ** b
const { d1 =
  1, d2
  = 2 } = a
function f(x =
  1, y
  = 2) {}
const f2 = (x: any =
  1) => x
class K {
  p =
    1
  q
    = 2
  static r: number =
    3
  readonly s?: number
    = 4
  ['t'] =
    5
  accessor u =
    6
  declare w: 1
}
type T1 =
  1
type T2
  = 1
type T3 =
  | 1
  | 2
type T4 = 1 |
  2
type T5 = 1
  | 2
type T6 = 1 &
  2
type T7 = 1
  & 2
type T8<X> = X extends 1 ?
  2 :
  3
type T9<X> = X extends 1
  ? 2
  : 3
type T10<X =
  1> = X
enum E {
  A =
    1,
  B
    = 2,
}
import i1 =
  require('x')
const ñ = '𝒳' +
  'é'
  + `
` + 1
