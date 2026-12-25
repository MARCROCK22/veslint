// above
const a = 1 // beside
/* block */
const b = 2 /* block beside */
const c = 3; // eslint notes
const d = 4 // istanbul ignore next
const e = 5 // jshint x
// global foo
const f = 6 // global foo
const g = 7 // pragma: x
const h = 8 // Pragma: x
function k() { // after brace
  // own line
  return 1 // ñandú 𝒳
}
  // indented
const l = [
  1, // one
  // two
  2,
]
/* x */ // after a block
const m = 9 /* y */ // after two
// @ts-expect-error
const n: string = 1 // @ts-ignore
const o = 1 // exported
const p = 1 //jscs: z
const q = 1 // falls through
const r = 1 //
