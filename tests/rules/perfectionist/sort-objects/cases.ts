declare const x: any, other: any, key: string;
declare function use(value: unknown): any;

export const simple = { c: 1, a: 2, B: 3 };
export const kinds = {
  method() {},
  arrow: () => 1,
  'quoted-key': 1,
  [key]: 2,
  [`t${key}`]: 3,
  10: 'ten',
  9: 'nine',
  get accessor() { return 1; },
  set accessor(value) {},
  async *generator() {},
  x,
};
export const spread = { d: 1, c: 2, ...other, b: 3, a: 4 };
export const nested = { b: { d: 1, c: 2 }, a: [{ f: 1, e: 2 }] };
export const comments = {
  // b
  b: 1,
  /** a */
  a: 2, // after a
  zz: 0,
  // eslint-disable-next-line perfectionist/sort-objects
  z: 3,
  d: 4,

  c: 5
};
const { r, q } = other;
const { n = 1, m = n, l } = other;
const { k = j, j } = other;
const { i: { h } = { h: 1 }, g = h } = other;
const { f = () => e, e } = other;
const { [key]: d1 = 1, c1 = d1, ...rest } = other;
let b1, a1;
({ b1, a1 = b1 } = other);
[{ b1, a1 }] = other;
function parameters({ b, a }: { b: 1; a: 2 }, { d = 1, c = d } = other) {}
const arrow = ({ b, a = b, ...others }) => a;
for (const { t, s } of other) use({ t, s });
try {} catch ({ stack, message }) {}
use({ b: 1, a: 2 } as const);
use({ b: 1 });
export { r, q, m, l, k, j, h, g, f, e, c1, rest, parameters, arrow };
const circular = { b: () => circular.a, a: () => circular.b };
const { v = u, u = v, w = v } = other;
