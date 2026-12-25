declare let x: number, y: number, ñ: number;
declare const big: bigint, mixed: number | bigint, any: any;
declare const list: number[];
declare function call(...all: number[]): number;
const a = x * -1;
const b = -1 * x;
const c = x / -1;
const d = -1 / x;
const e = -1 * -1;
const f = x * 1;
const g = -x * -1;
const h = x + y * -1;
const i = (x + y) * -1;
const j = (x, y) * -1;
const k = x * y * -1;
const l = -1 * x * y;
const m = list[0]! * -1;
const n = call(x) * -1;
const o = x++ * -1;
const p = --x * -1;
const q = (x as number) * -1;
const r = x ** 2 * -1;
const s = big * -1n;
const t = (big as any) * -1;
const u = (mixed as number) * -1;
const v = any * -1;
const w = 5n * -1;
const z = BigInt(1) * -1;
const aa = big * -1;
const ab = x /* gone */ * -1;
const ac = call(/* kept */ x) * -1;
const ad = /* before */ x * -1 /* after */;
const ae = (x * -1).toFixed();
const af = (x * -1) ** 2;
const ag = `${x * -1}`;
const ah = y-x*-1;
const ai = y+x*-1;
const aj = y - x * -1;
const ak = typeof(x)*-1;
const al = +x * -1;
const am = !x * -1;
const an = (() => 1)() * -1;
const ao = ñ * -1 + 'ñ 😀'.length * -1;
const ap = x * (-1);
const aq = x * -1.0;
const ar = x * -0x1;
const as2 = await_(x) * -1;
declare function await_(n: number): number;
function returned() {
  return x*-1;
}
function returned2() {
  return-1*x;
}
let as_ = y
x * -1
let at = y
;[x][0]! * -1
async function wait() {
  return (await call(x)) * -1;
}
const ternary = (x ? 1 : 2) * -1;
const assigned = (y = 2) * -1;
const nonNull = x! * -1;
const asserted = <number>x * -1;
const news = new Date().getTime() * -1;
const inside = x*-1 in list;
class K {
  #p = 1;
  read() {
    return this.#p * -1;
  }
}
