// Reported and fixed.
let a = undefined;
let b: string | undefined = undefined;
let c = (undefined);
let d = undefined, e, f = undefined;
export let g = undefined;
let h=undefined;
let i
  = undefined;
for (let j = undefined; ; ) {}
let ñ = undefined, 𐐀: any = undefined;
namespace N {
  export let k = undefined;
}
class C {
  static {
    let l = undefined;
  }
}
let m = \u0075ndefined;
// Reported and not fixed: a var, a pattern or a comment.
var n = undefined;
var o: any = undefined, p = undefined;
let [q] = undefined as any, [r] = undefined;
let { s } = undefined;
let t /* comment */ = undefined;
let u = /* comment */ undefined;
let v = // comment
  undefined;
let w = (undefined /* comment */);
let x = undefined; // comment
let y: /* inside the type */ any = undefined;
// Not reported.
const z = undefined;
using aa = undefined;
let bb = undefined as any;
let cc = undefined!;
let dd = void 0;
let ee = [undefined];
let ff = null;
let gg!: string;
class Fields {
  hh = undefined;
}
function parameter(ii = undefined) {}
function shadowed(undefined: any) {
  let jj = undefined;
  {
    let kk = undefined;
  }
}
{
  const undefined: any = 1;
  let ll = undefined;
}
async function dispose() {
  await using mm = undefined;
}
declare let nn: undefined;
export { a, b, c, d, e, f, h, i, ñ, 𐐀, N, C, m, n, o, p, q, r, s, t, u, v, w, x, y, z, aa, bb, cc, dd, ee, ff, gg, Fields, parameter, shadowed, dispose, nn };
