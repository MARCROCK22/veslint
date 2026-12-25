declare let x: number, y: number, limit: number;
declare const big: bigint, mixed: number | bigint, box: { x: number; big: bigint }, any: any;
declare function call(): number;
const a = x < 0 ? -x : x;
const b = x <= 0 ? -x : x;
const c = x > 0 ? x : -x;
const d = x >= 0 ? x : -x;
const e = 0 > x ? -x : x;
const f = 0 < x ? x : -x;
const g = x < 0 ? 0 - x : x;
const h = x < 0 ? x * -1 : x;
const i = x < 0 ? -1 * x : x;
const j = x < 0 ? x : -x;
const k = x < 1 ? -x : x;
const l = x < 0 ? -y : x;
const m = x === 0 ? -x : x;
const n = box.x < 0 ? -box.x : box.x;
const o = box.x < 0 ? -box['x'] : box.x;
const p = big < 0 ? -big : big;
const q = big < 0n ? -big : big;
const r = mixed < 0 ? -mixed : mixed;
const s = (big as any) < 0 ? -(big as any) : (big as any);
const t = any < 0 ? -any : any;
const u = (x as number) < 0 ? -x : x;
const v = (x) < 0 ? -(x) : (x);
const w = call() < 0 ? -call() : call();
const z = x /* gone */ < 0 ? -x : x;
const aa = (/* kept */ x) < 0 ? -x : x;
const ab = x < 0 ? -(x) : (/* gone */ x);
const ac = (x < 0 ? -x : x) + 'ñ 😀';
const ad = x! < 0 ? -x! : x!;
const ae = -0 < x ? x : -x;
const af = 5 < 0 ? -5 : 5;
const ba = x > limit || x < -limit;
const bb = x >= limit || x <= -limit;
const bc = x < -limit || x > limit;
const bd = limit < x || -limit > x;
const be = -limit > x || limit < x;
const bf = x > limit || x <= -limit;
const bg = x > limit && x < -limit;
const bh = x > 5 || x < -5;
const bi = x > 5 || x < 0 - 5;
const bj = x > 5 || x < -1 * 5;
const bk = x > 5n || x < -5n;
const bl = big > 5 || big < -5;
const bm = x > (limit as number) || x < -limit;
const bn = x > (limit) || x < -(limit);
const bo = x > box.x || x < -box.x;
const bp = x > limit || x < -limit || y;
const bq = y || x > limit || x < -limit;
const br = x > limit /* gone */ || x < -limit;
const bs = !(x > limit || x < -limit);
function annotated(n: bigint, m: 1n | 2, o: number & 1n, p = 1n, { q = 2n, r } = { r: 1n }, ...rest: bigint[]) {
  return [
    n < 0 ? -n : n,
    m < 0 ? -m : m,
    o < 0 ? -o : o,
    p < 0 ? -p : p,
    q < 0 ? -q : q,
    r < 0 ? -r : r,
    rest[0]! < 0 ? -rest[0]! : rest[0]!,
  ];
}
const literal = -1n;
const made = BigInt(1);
const typed: bigint = made;
const asserted = any as bigint;
const satisfied = any satisfies bigint;
let later;
later = 1n;
const all = [
  literal < 0 ? -literal : literal,
  made < 0 ? -made : made,
  typed < 0 ? -typed : typed,
  asserted < 0 ? -asserted : asserted,
  satisfied < 0 ? -satisfied : satisfied,
  later < 0 ? -later : later,
  (any as bigint) < 0 ? -any : any,
  (any as bigint)! < 0 ? -any : any,
];
class K {
  n = 1;
  #n = 1;
  read() {
    return [this.n < 0 ? -this.n : this.n, this.#n < 0 ? -this.#n : this.#n, this < 0 ? -this : this];
  }
}
function returned() {
  return(x < 0 ? -x : x);
}
const typeofed = typeof(x < 0 ? -x : x);
const inside = x<0?-x:x;
function keyword() {
  if (x) return!x < 0 ? -x : x;
  return x < 0 ? -x : x;
}
for (const item of [1, 2n]) item < 0 ? -item : item;
