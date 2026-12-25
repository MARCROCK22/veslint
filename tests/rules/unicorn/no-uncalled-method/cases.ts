/* Comments and Unicode: ñ 😀 */
const list = [1, 2];
const text = 'ñ 😀';
export const a = list.map;
export const b = text.trim;
export const c = list['filter'], d = text[`at`], e = text?.trim, f = list!.map;
list.map(String); (list.map)(String); (list as number[]).map!(String); new (list.at as any)(); text.replace``;
export const g = list.map.bind(list), h = list.slice.call(list, 1), i = list.map.name;
Reflect.apply(list.at, list, [0]); Reflect.apply(String, list.at, []);
export const j = typeof list.map, k = typeof (list.map as unknown);
(list as any).map = 1; delete (list as any).filter; ({ a: (list as any).at } = { a: 1 }); (list as any).keys++;
export const l = Array.prototype.map, m = String.prototype.trim, n = Array['prototype'].map;
declare const array: unknown, string: unknown, anything: any, union: string | string[], tuple: [number, string], ro: readonly string[];
const alias = array as any, second = alias, text2 = string as any;
export const o = second.map, p = text2.trim, q = anything.map, r = union.at, s = tuple.join, t = ro.values, u = union.length;
function generic<T extends string, U extends number[]>(value: T, items: U) { return [value.trim, items.pop, value.length]; }
let array2 = array as any; export const v = array2.map; array2 = 1;
class Text extends String { method() { return this.trim; } }
class List extends Array<number> { method() { return [this.map, super.map, new List().map]; } }
export const { map } = list, w = list /* a */ . /* b */ map;
export const x = [generic, Text, List, Array.from([1]).join, 'a'.trim, `a`.trim, [1].map, ('a' + 'b').trim];
const { trim } = text; const [named = list.map] = [];
if (text.trim) { trim; named; }
export const y = text[(() => 'trim')() as 'trim'], z = list[Symbol.iterator], aa = list[0], bb = list['no'];
