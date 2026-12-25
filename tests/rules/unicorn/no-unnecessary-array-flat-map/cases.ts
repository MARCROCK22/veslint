export {};
interface Item { id: string; active: boolean; values: number[]; type?: 'a' | 'b' }
declare const array: Item[];
declare const strings: string[];
declare const numbers: Int8Array & { flatMap(callback: (value: number) => number[]): number[] };
declare const set: Set<number> & { flatMap(callback: (value: number) => number[]): number[] };
declare const iterator: IteratorObject<number>;
declare const generator: Generator<number>;
declare const map: Map<string, number>;
declare const anything: any;
declare const mixed: string[] | Set<string>;
declare const maybe: string[] | undefined;
declare const primitive: string | number | undefined;
declare const nested: string | string[];
declare const object: { value: `item:${string}`; readonly symbol: unique symbol; literal: 1 };
declare const condition: boolean;
declare function use(...values: unknown[]): number;

export const a = array.flatMap(item => [item]);
export const b = array.flatMap((item: Item) => [item.id]);
export const c = array.flatMap(item => condition ? [item] : []);
export const d = array.filter(item => item.active).flatMap(item => [item.id]);
export const e = array.filter(item => item.active).flatMap(item => [{ id: item.id }]);
export const f = array.filter(item => item.active).flatMap(item => ([(use(item), item.id)]));
export const g = array.filter(item => item.active).flatMap(item => [item.id = 'é😀']);
export const h = array.filter(item => item.active).flatMap(item => [/* keep */ item.id]);
export const i = array.filter(item => item.active).flatMap(item => [{ /* kept */ a: 1 }]);
export const j = array.filter<Item>(item => item.active).flatMap(item => [item.id]);
export const k = array.filter(item => item.active).flatMap<string>(item => [item.id]);
export const l = array.filter(item => item.active, 1).flatMap(item => [item.id]);
export const m = array.filter(item => item.active)!.flatMap(item => [item.id]);
export const n = array
  .filter(item => item.active) // é
  .flatMap(item => [
    item.id,
  ]);
export const o = array.flatMap(() => [1]);
export const p = array.flatMap(() => condition ? [1] : [2, 3]);
export const q = array.flatMap(() => condition ? (condition ? [1] : [2, 3]) : [4]);
export const r = array.flatMap((item, index) => [{ item, index }]);
export const s = array.flatMap((item, index) => ([{ item, index }]));
export const t = array.flatMap(item => condition ? [item.type ? 'x' : 'y'] : []);
export const u = array.flatMap(() => {return[1];});
export const v = array.flatMap(() => { if (condition) { return [primitive]; } return [2, 3]; });
export const w = array.flatMap(function () { return [/* keep */ 1]; });
export const x = array.flatMap(function () { return [(/* kept */ 1 /* kept */)]; });
export const y = array.flatMap(() => [object.value]);
export const z = array.flatMap(() => [object.symbol]);
export const aa = array.flatMap(() => [object.literal]);
export const ab = array.flatMap(() => [use(1)]);
export const ac = array.flatMap(() => [(use(1), 2)]);
export const ad = array.flatMap(() => [() => [1]]);
export const ae = array.flatMap(() => [null]);
export const af = array.flatMap(() => [undefined]);
export const ag = array.flatMap(item => condition ? [item.id] : ['a', 'b']);
export const ah = strings.flatMap((value, index) => index ? [value] : []);
export const ai = maybe!.flatMap((value, index) => [value + index]);
export const aj = maybe?.flatMap((value, index) => [value + index]);
export const ak = anything.flatMap((value: string) => [value]);
export const al = anything.flatMap(() => [1]);
export const am = numbers.flatMap(value => [value]);
export const an = [1, 2].flatMap(value => [value * 2], undefined);
export const ao = array.flatMap(value => [value satisfies Item]);
export const ap = array.flatMap(() => [1] as number[]);
export const aq = array.flatMap(() => ([1])!);
export const ar = array.flatMap(() => [`a${condition}`,]);
export const as_ = array.map(item => item.values).flatMap(values => [values]);
export const at = array.map(item => item.values).flatMap((values, index) => [values]);
export const au = [...iterator].flatMap((value, index) => [value + index]);
export const av = iterator.toArray().flatMap((value, index) => [value + index]);
export const aw = array.flatMap(() => [array.flatMap(() => [1])]);
class List extends Array<string> {
  read() {
    return super.flatMap(value => [value]);
  }
  other() {
    return this.flatMap((value, index) => [value + index]);
  }
}

// Not reported.
array.flatMap(item => [item, item]);
array.flatMap(item => [...item.values]);
array.flatMap(item => []);
array.flatMap(item => [, item]);
array.flatMap(item => [,]);
array.flatMap(item => item.values);
array.flatMap((item): Item[] => [item]);
array.flatMap(async item => [item]);
array.flatMap(<T,>(item: T) => [1]);
array.flatMap(item => { return [item]; });
array.flatMap(({ id }) => [array]);
array.flatMap((item, index) => [item]);
array.flatMap((item, index) => [nested]);
array.flatMap?.(item => [item]);
array['flatMap'](item => [item]);
array.flatMap(...[(item: Item) => [item]]);
set.flatMap(value => [value]);
set.flatMap((value, index) => [1]);
mixed.flatMap((value: string) => [value]);
iterator.flatMap(value => [value]);
iterator.flatMap(() => [1]);
generator.flatMap(() => [1]);
map.values().flatMap(value => [value]);
map.entries().filter(Boolean).flatMap(([, value]) => [1]);
[1, 2][Symbol.iterator]().flatMap(value => [value]);
'a1b2'.matchAll(/\d/g).flatMap(value => [value]);
Iterator.from([1]).flatMap(value => [value]);
globalThis.Iterator.from([1]).map(value => value).flatMap(() => [1]);
anything.flatMap(() => [1]).toArray();
anything.flatMap(() => [1]).filter(Boolean).take(2).toArray();
anything[Symbol.iterator]().flatMap(() => [1]);
(condition ? map.keys() : anything).flatMap(() => [1]);
(anything || map.keys()).flatMap(() => [1]);
const method = 'map';
map.keys()[method](value => value).flatMap(() => [1]);
const keys = map.keys();
keys.flatMap(() => [1]);
function* create() { yield 1; }
create().flatMap(() => [1]);
const make = create;
make().flatMap(() => [1]);
const created = make();
created!.flatMap(() => [1]);
({ flatMap(callback: () => number[]) { return callback(); } }).flatMap(() => [1]);
declare const flags: { flag: boolean; on?: true };
export const flagged = array.flatMap(() => [flags.flag]);
export const on = array.flatMap(() => [flags.on]);
