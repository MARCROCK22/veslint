declare const object: Record<PropertyKey, unknown>;
declare const text: string;
declare const flag: boolean;
declare const source: { list: string[]; big: bigint; name: string; at: Date; any: any; unknown: unknown };

// Literals and expressions.
object[{} as never];
export const direct = [
  object['a'], object[1], object[0.5], object[-0.5], object[-1], object[`a${text}`], object[text],
  // @ts-ignore
  object[4n], object[-4n], object[9007199254740991], object[9007199254740992], object[-9007199254740992],
  // @ts-ignore
  object[1e400], object[-1e400], object[{}], object[[]], object[[text]], object[() => {}], object[function () {}],
  // @ts-ignore
  object[class {}], object[new Date()], object[/a/], object[null], object[undefined], object[true],
  // @ts-ignore
  object[(text, {})], object[flag ? 'a' : {}], object[flag ? 'a' : 1], object[flag ? text : 'a'],
  // @ts-ignore
  object[text || {}], object[!{}], object[typeof {}], object[await import('node:fs')], object[text as unknown as object],
  // @ts-ignore
  object?.[{}], object?.[[]]?.a, object[{}]!, object[({})!], object[<string[]>text], object[[] satisfies string[]],
];

// Globals.
export const globals = [
  // @ts-ignore
  object[Math], object[JSON], object[NaN], object[Infinity], object[-Infinity], object[globalThis], object[Date],
  // @ts-ignore
  object[parseInt], object[Symbol], object[Symbol.iterator], object[Object.keys], object[Math.PI], object[Math.max],
  // @ts-ignore
  object[globalThis.Math], object[globalThis['JSON']], object[self.Array], object[window.Reflect], object[window.name],
  // @ts-ignore
  object[Number.NaN], object[Number.MAX_SAFE_INTEGER], object[Number.MAX_VALUE], object[Number.EPSILON],
  // @ts-ignore
  object[document], object[document.body], object[String(1)], object[AggregateError], object[WeakRef], object[Proxy],
];
export function shadowed(Math: string, NaN: string, self: { Math: string }) {
  return [object[Math], object[NaN], object[self.Math]];
}

// Types.
export const typed = [
  // @ts-ignore
  object[source.list], object[source.big], object[source.name], object[source.at], object[source.any],
  // @ts-ignore
  object[source.unknown], object[source.list.length], object[source.list.join()], object[source.at.getTime()],
  // @ts-ignore
  object[source.list.map(String)], object[source.name.length], object[source.list[0]!], object[source],
];
declare const s: unique symbol;
declare const brand: string & { brand: true };
declare const both: { a: string } & { b: string };
declare const either: string | { a: string };
declare const upper: Uppercase<string>;
declare const template: `a${string}`;
declare const huge: 9007199254740992;
declare const big: 5n;
declare const call: () => void;
declare const make: new () => object;
declare const empty: {};
declare const tuple: readonly [string];
declare const keys: keyof typeof source;
declare const boxed: String;
declare const nothing: never;
declare const bool: boolean;
declare const undef: undefined;
export const declared = [
  // @ts-ignore
  object[s], object[brand], object[both], object[either], object[upper], object[template], object[huge], object[big],
  // @ts-ignore
  object[call], object[make], object[empty], object[tuple], object[keys], object[boxed], object[nothing], object[bool],
  // @ts-ignore
  object[undef],
];
export function generic<T, K extends string, O extends object, U extends string | { a: 1 }, P extends PropertyKey>(
  t: T, k: K, o: O, u: U, p: P, t2: T[], l: Lowercase<K>, i: O[keyof O],
) {
  // @ts-ignore
  return [object[t], object[k], object[o], object[u], object[p], object[t2], object[l], object[i]];
}
export function narrowed(input: object | string | 9007199254740992) {
  if (typeof input === 'string') {
    return object[input];
  }
  // @ts-ignore
  return typeof input === 'number' ? object[input] : object[input];
}

// Enums.
enum Key { A, B = 'ñ 😀', Large = 9007199254740992, Safe = 5 }
const enum Fixed { A = -9007199254740992 }
const large = Key.Large;
const safe = Key.Safe;
export const enums = [
  // @ts-ignore
  object[Key], object[Key.A], object[Key.B], object[Key['Large']], object[Key.Safe], object[Fixed.A], object[large], object[safe],
  object[Key[1]!],
];

// Names.
const plain = {};
const alias = plain;
const frozen = Object.freeze({});
const made = new Map<string, string>();
const name = 'name';
const cast = {} as unknown as string;
let changed: unknown = {};
changed = 'a';
function called() {}
class Class { static key = 'a'; static list = ['a']; }
export const named = [
  // @ts-ignore
  object[plain], object[alias], object[frozen], object[made], object[name], object[cast], object[changed as string],
  // @ts-ignore
  object[called], object[Class], object[Class.key], object[Class.list], object[Class.name],
];

// Definitions.
export const literal = {
  // @ts-ignore
  [{}]: 1, [[]]: 1, [4n]: 1, 4n: 1, 9007199254740992: 1, 1: 1, a: 1, [text]: 1, 'b': 1, [name]() {}, [plain]() {},
  // @ts-ignore
  get [{}]() { return 1; }, set 5n(value: number) {}, 1e400: 1,
};
// @ts-ignore
export const { [plain]: taken, 4n: four, [text]: some, a: { [[]]: deep } } = literal;
export abstract class Members {
  // @ts-ignore
  [{}] = 1;
  // @ts-ignore
  4n = 1;
  // @ts-ignore
  static [plain]() {}
  // @ts-ignore
  accessor [[]] = 1;
  // @ts-ignore
  abstract [{}]: string;
  // @ts-ignore
  abstract [plain](): void;
  // @ts-ignore
  abstract accessor 9007199254740992: string;
  // @ts-ignore
  get 6n() { return 1; }
  [Symbol.iterator]() {}
  #hidden = 1;
  9007199254740991 = 1;
}
export interface Shape {
  // @ts-ignore
  [plain]: string;
  // @ts-ignore
  4n: string;
}
type First = Second;
type Second = First;
export function circular(first: First) {
  return object[first];
}
