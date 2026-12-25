export {};
declare const array: { foo: number; bar?: number }[];
declare const numbers: Int8Array;
declare const set: Set<number> & { some(callback: (value: number) => boolean): boolean };
declare const maybe: number[] | undefined;
declare const either: number[] | Set<number>;
declare function test(value: unknown): boolean;
interface Item { enabled: boolean }

export const a = !array.some(element => test(element));
export const b = !array.every((element) => !test(element));
export const c = !array.some(element => element.foo && element.bar);
export const d = !array.some(element => (test(element)));
export const e = !array.some(element => ((/* ñ */ test(element) /* 😀 */)));
export const f = !array.some(element => !({}));
export const g = !array.some(element => !(test(element), test(1)));
export const h = !array.some(element => !{ foo: element }.foo);
export const i = !array.every(function (element) { return !test(element); }, undefined);
export const j = !array.every(function (element) { return test(element) as boolean; });
export const k = !((array.some(element => element.foo === 1)));
export const l = !(array.every(element => element.foo) as boolean);
export const m = !array.every(element => element.foo)!;
export const n = !numbers.some(value => value > 1);
export const o = !maybe!.some(value => value > 1);
export const p = !array.some(element => element.foo ?? 1);
export const q = !array.some(element => typeof element === 'string');
export const r = !array.some(element => () => element);
export const s = !!array.some(element => test(element));
export const t = !array.some(element => !!element.foo);
export const u = ! /* keep */ array.some(element => test(element));
export const v = !array.some(element => test(/* keep */ element));
export const w = !array.some(/* outside */ element => test(element) /* outside */);
export const x = !array.some(element => { /* outside */ return test(element); });
export const y = !array.some(element => !/* keep */element);
export const z = !['é😀', '\u2028'].every(element => element);
!array.some(element => test(element)), test(1);
test(a)
!array.some(element => test(element))
test(b)
![1].every(element => test(element))
test(c)
!(array.some(element => test(element)))
test(d)
!{ array: [1] }.array.some(value => value);
!{ array: [1] }.array.some(value => value);
!function () { return [1]; }().some(value => value);
!class { static list = [1]; }.list.some(value => value);
!/a/.exec('a')!.some(value => value);
const arrow = () => !{ array: [1] }.array.some(value => value);
const other = () => !function () { return [1]; }().some(value => value);
for (let index = !{ array: [1] }.array.some(value => value); index;) break;
export default !class { static list = [1]; }.list.some(value => value);

function returns() {
  if (test(1)) return!array.some(element => test(element));
  if (test(2)) return !
    array.some(element => test(element));
  if (test(3)) return !
    array.some(element => test(element)) && test(4)
  if (test(5)) return (!
    array.some(element => test(element)));
  if (test(6)) throw!array.every(element => test(element));
  throw !
    array.some(element => test(element)) || 1;
}
function* yields() {
  yield!array.some(element => test(element));
  yield !
    array.some(element => test(element));
  yield !
    array.some(element => test(element)) && test(1);
  yield (!
    array.some(element => test(element)));
  yield* !
    array.some(element => test(element)) as unknown as number[];
  const value = yield !array.some(element => test(element));
  return typeof!array.some(element => test(element)) + void!array.every(element => test(value));
}
async function awaits() {
  await!array.some(element => test(element));
  for (const value of!array.some(element => test(element)) ? [1] : [2]) test(value);
  for (const value in!array.some(element => test(element)) ? [1] : [2]) test(value);
  if ('a' in!array as unknown) return;
  switch (true) {
    case!array.some(element => test(element)):
      break;
  }
  do test(1); while (!array.some(element => test(element)))
  if (test(1)) test(2); else!array.some(element => test(element));
}

// Not reported.
!array.some(Boolean);
!array.some();
!array.some(...[(element: unknown) => test(element)]);
!array.some(element => test(element), 1, 2);
!array?.some(element => test(element));
!array.some?.(element => test(element));
!array['some'](element => test(element));
!array.some<string>(element => test(element));
!array.some((element): boolean => test(element));
!array.some(<T,>(element: T) => test(element));
!array.some(async element => test(element));
!array.some(function* (element) { yield element; });
!array.some(element => { test(element); });
!array.some(element => { return; });
!array.some(element => { test(1); return test(element); });
!set.some(element => element > 1);
!either.some(element => element > 1);
!'text'.some(element => test(element));
!new Set([1]).some(element => test(element));
-array.some(element => test(element));
!array.filter(element => test(element));
!(array.some(element => test(element)) && test(1));
export { returns, yields, awaits, arrow, other };
export type { Item };
