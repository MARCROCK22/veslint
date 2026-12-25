export {};
interface Item { a: number; b: number; list: number[]; some(callback: (item: Item) => unknown): boolean }
declare const array: Item[];
declare const typed: Int8Array;
declare const set: Set<Item> & { some(callback: (item: Item) => unknown): boolean };
declare const maybe: Item[] | undefined;
declare const object: { list: Item[]; [key: string]: Item[] };
declare const key: string;
declare function test(...values: unknown[]): boolean;

export const a = array.some(item => item.a) || array.some(item => item.b);
export const b = array.every(item => item.a) && array.every(item => item.b);
export const c = array.some(item => item.a) || array.some(item => item.b) || array.some(item => test(item));
export const d = array.some(item => item.a) || (array.some(item => item.b) || array.some(item => test(item)));
export const e = array.some(item => item.a && item.b) || array.some(item => item.b || item.a);
export const f = array.every(item => item.a && item.b) && array.every(item => item.b || item.a);
export const g = array.every(item => item.a ?? item.b) && array.every(item => (item.b));
export const h = array.some(item => item.a ? 1 : 2) || array.some(item => (item.b, 1));
export const i = array.some(item => item.a = 1) || array.some(item => () => item);
export const j = array.some(item => item.a as number) || array.some(item => item.b!);
export const k = array.some(item => item.a satisfies number) || array.some(item => <number>item.b);
export const l = array.some((item: Item) => item.a) || array.some((item: Item) => item.b);
export const m = array.some((item?) => item!.a) || array.some((item?) => item!.b);
export const n = array.some((item) => item.a) || array.some(item => item.b);
export const o = object.list.some(ñ => ñ.a) || object.list.some(ñ => ñ.b);
export const p = object['list'].some(item => item.a) || object.list.some(item => item.b);
export const q = object[key].some(item => item.a) || object[key].some(item => item.b);
export const r = typed.some(item => item > 1) || typed.some(item => item < 0);
export const s = maybe!.some(item => item.a) || maybe!.some(item => item.b);
export const t = array.some(item => item.a /* é😀 */) || array.some(item => item.b);
export const u = array.some(item => item.a) || /* é😀 */ array.some(item => item.b);
export const v = /* é */ array.some(item => item.a) || array.some(item => item.b) /* 😀 */;
export const w = !(array.some(item => item.a) || array.some(item => item.b));
export const x = test(1) && (array.some(item => item.a) || array.some(item => item.b));
export const y = array.some(item => item.list.some(value => value > 1) || item.list.some(value => value < 0))
  || array.some(item => item.a);
export const z = (array).some(item => item.a) || (array.some)(item => item.b);
export const aa = array.some(item => ({ a: item })) || array.some(item => item instanceof Date);
export function* yields() {
  yield array.some(item => item.a) || array.some(item => item.b);
}
if (array.every(item => item.a)
  && array.every(item => item.b)) test(1);

// Not reported.
array.some(item => item.a) && array.some(item => item.b);
array.every(item => item.a) || array.every(item => item.b);
array.some(item => item.a) ?? array.some(item => item.b);
array.some(item => item.a) || array.some(other => other.b);
array.some(item => item.a) || array.some((item: Item) => item.b);
array.some(item => item.a) || object.list.some(item => item.b);
array.some(item => item.a) || array.some(item => item.b) || test(1);
array.some(item => item.a) || array.every(item => item.b);
array.some(item => { return item.a; }) || array.some(item => item.b);
array.some((item, index) => item.a) || array.some((item, index) => item.b);
array.some(({ a }) => a) || array.some(({ a }) => a);
array.some(async item => item.a) || array.some(async item => item.b);
array.some((item): boolean => !item.a) || array.some((item): boolean => !item.b);
array.some(item => item.a, 1) || array.some(item => item.b, 1);
array.some<Item>(item => item.a) || array.some<Item>(item => item.b);
array?.some(item => item.a) || array?.some(item => item.b);
array.some(Boolean) || array.some(Boolean);
test().some(item => item.a) || test().some(item => item.b);
array['some'](item => item.a) || array['some'](item => item.b);
set.some(item => item.a) || set.some(item => item.b);
