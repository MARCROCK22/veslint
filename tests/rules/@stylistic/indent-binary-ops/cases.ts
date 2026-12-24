declare const a: any, b: any, c: any, d: any
if (
  a
    && b
) {}
if (
  a &&
    b &&
      c
) {}
if (a
  && b
) {}
if (a &&
  b
) {}
const x1 = a +
b +
    c
const x2 = a
  + b
    + c
const x3 =
  a
    || b
const x4 = (
  a
  || b
    || c
)
const x5 = {
  p: a
  && b,
  q: a
    && b,
}
function f(...args: any[]) {
  return a
  && b
    && c
}
function g() {
  return (
    a
      || b && c
    || d
  )
}
type U1 =
  | 'a'
    | 'b'
type U2 = 'a'
| 'b'
    | 'c'
type U3 = {
  x: 'a'
  | 'b'
}
type I1 = { a: 1 }
& { b: 2 }
    & { c: 3 }
type I2 =
  & { a: 1 }
      & { b: 2 }
function h(x:
  | string
      | number) {}
type Cond<T> = T extends string
| number ? 1 : 2
const x6 = a ? b
+ c : d
const x7 = [
  a
  + b,
  a
      + b,
]
const x8 = f(a
+ b, c
    + d)
const x9 = `${a
+ b}`
const x10 = a /* c */
      + /* d */ b
const x11 = a // c
      // e
+ b
const x12 = a
      in b
const x13 = a
instanceof b
const x14 = a as string
    + b
const x15 = (a
    + b) * c
      - d
const x16 = a
        ?? b
  ?? c
	if (
	  a
		&& b
	) {}
while (a
      && b) {}
const x17 = (a && b) ||
(c && d)
const x18 = !(a
&& b)
const x19 = a
  .foo(b
  && c)
  .bar
      && d
class K {
  p = a
  + b

  m(): 'x'
  | 'y' { return a }
}
enum E {
  A = 1
  << 2,
}
const same = a + b
const x20 = a === b
&& typeof c === 'x'
      && d
