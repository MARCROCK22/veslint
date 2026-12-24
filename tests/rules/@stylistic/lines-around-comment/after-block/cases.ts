/* first */
const a = 1
/* block */
const b = 2
// line
const c = 3

// line spaced

const d = 4

/* block spaced */

const e = 5 // trailing
const f = 6 /* trailing block */
/* leading */ const g = 7
// run one
// run two
const h = 8
/* multi
   line */
// then line
const i = 9
// eslint notes
const j = 10
/* istanbul ignore next */
const k = 11
// pragma: keep
const l = 12
/* ñandú 𝒳 */
const m = 13
function n() {
  // start line
  const x = 1
  /* middle */
  return x
  // end line
}
function o() {
  /* start block */
  const x = 1
  return x
  /* end block */
}
function p() { // beside brace
  // after beside
}
function q() {
  // only
}
if (a) {
  /* start */
  n()
  /* end */
} else {
  // start
  n()
  // end
}
class K {
  // start
  x = 1
  /* middle */
  y = 2
  // end
}
class K2 {
  /* start */
  static {
    // start static
    n()
    // end static
  }
  /* end */
}
const obj = {
  // start
  a: 1,
  /* middle */
  b: 2,
  // end
}
const { /* p */ q1,
  // in pattern
  r1,
  /* end */
} = {} as any
const arr = [
  // start
  1,
  /* middle */
  2,
  // end
]
const [
  /* start */
  s1,
  // end
] = arr
interface I {
  // start
  a: 1
  /* middle */
  b: 2
  // end
}
type T = {
  /* start */
  a: 1
  // middle
  b: 2
  /* end */
}
enum E {
  // start
  A,
  /* middle */
  B,
  // end
}
declare module 'm' {
  /* start */
  const a: 1
  // middle
  const b: 2
  /* end */
}
namespace N {
  // start
  export const a = 1
  // end
}
switch (a) {
  // start switch
  case 1:
    // start case
    n()
    // end case
  /* before default */
  default:
    n()
  // end switch
}
switch (
  // in discriminant
  a
) {
  /* start */
}
n(
  // argument
  // more
)
const fn = () => {
  /* start */
}
const tpl = `
// not a comment
${/* in template */ a}
`
/** JSDoc */
function documented() {}
/* a */ /* b */
const last = 1
/*
 */ const afterBlock = 1
// final
