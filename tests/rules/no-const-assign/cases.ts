declare let x: any;

// Reported (TypeScript reports them too).
const a = 0;
// @ts-expect-error
a = 1;
const b = 0;
// @ts-expect-error
b += 1;
const c = 0;
// @ts-expect-error
c++;
const { d } = x;
// @ts-expect-error
d = 1;
const e = 0;
// @ts-expect-error
for (e of [1]) {}

// Not reported.
let g = 0;
g = 1;
const h = 0;
const i = h + 1;
for (const j of [1]) {}

// The constant of a loop, and an assignment through a type.
for (const k of [1]) {
  // @ts-expect-error
  k = 2;
}
for (const l in x) {
  // @ts-expect-error
  l += '';
}
for (const [m, { n }] of x) {
  // @ts-expect-error
  [m, n] = x;
}
for (const o of [1]) x.push((o as number) = 1, (<number>o)++, o! = 3);
for (let p of [1]) p = 2;
for (var q of [1]) q = 2;
export async function used(list: AsyncIterable<Disposable>) {
  for await (const r of list) (r as unknown) = 1;
  // @ts-expect-error
  for (using s of [x as Disposable]) s = x;
}
