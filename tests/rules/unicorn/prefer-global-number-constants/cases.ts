const a = Number.NaN;
const b = Number.POSITIVE_INFINITY;
const c = Number.NEGATIVE_INFINITY;
const d = -Number.POSITIVE_INFINITY;
const e = globalThis.Number.NaN;
const f = window.Number.POSITIVE_INFINITY;
const g = Number['NaN'];
const h = Number?.NaN;
const i = Number.MAX_VALUE;
const j = Number /* gone */.NaN;
const { NaN: k, POSITIVE_INFINITY, NEGATIVE_INFINITY: l } = Number;
const { NaN: k2 = 1 } = Number;
function defaults() {
  const { POSITIVE_INFINITY = 1, ['NaN']: x } = Number;
  let NEGATIVE_INFINITY, y;
  ({ NEGATIVE_INFINITY, POSITIVE_INFINITY: y } = Number);
}
const m = 'ñ 😀' + Number.NaN;
const N = Number;
const n = N.NaN;
Object.is(a, Number.NaN);
typeof Number.NaN;
(Number.NaN).toFixed();
Number.POSITIVE_INFINITY.toFixed();
(Number as any).NaN = 1;
(Number as any).NaN;
Number.NaN!;
delete (Number as any).NaN;
[(Number as any).NaN] = [1];
function keyword() {
  if (a) return(Number).NaN;
  return Number.NaN;
}
function shadowed(NaN: number) {
  return [Number.NaN, Number.POSITIVE_INFINITY];
}
function shadowedNumber(Number: any) {
  return Number.NaN;
}
function type() {
  type Infinity = 1;
  interface NaN {}
  return [Number.NaN, Number.POSITIVE_INFINITY];
}
{
  const Infinity = 1;
  Number.POSITIVE_INFINITY;
  Number.NEGATIVE_INFINITY;
  Number.NaN;
}
for (const x in Number.NaN as any) x;
class K extends (Number.NaN as any) {
  a = Number.NaN;
}
