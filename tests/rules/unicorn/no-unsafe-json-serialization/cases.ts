declare const map: Map<string, number>;
declare const readonlyMap: ReadonlyMap<string, number>;
declare const set: Set<number>;
declare const weakMap: WeakMap<object, number>;
declare const weakSet: WeakSet<object>;
declare const big: bigint;
declare const callback: () => void;
declare const constructor_: new () => object;
declare const callable: { (): void; a: number };
declare const symbol: symbol;
declare const unique: unique symbol;
declare const pattern: RegExp;
declare const maybe: Map<string, number> | undefined;
declare const either: Map<string, number> | Set<number>;
declare const mixed: Map<string, number> | number[];
declare const unknown: unknown;
declare const name: string;
declare const replacer: (key: string, value: unknown) => unknown;
declare const generic: <T extends Map<string, number>>(value: T) => string;
class Cache extends Map<string, number> {}
declare const cache: Cache;
class Own {}
function hoisted() {}
let rewritten = function () {};
const shared = new Map([['a', 1]]);
const nested = { a: { b: new Set([1]) } };
const infinite = 1 / 0;
const missing = undefined;

JSON.stringify(map);
JSON.stringify(readonlyMap);
JSON.stringify(set);
JSON.stringify(weakMap);
JSON.stringify(weakSet);
JSON.stringify(big);
JSON.stringify(1n);
JSON.stringify(callback);
JSON.stringify(constructor_);
JSON.stringify(callable);
JSON.stringify(hoisted);
JSON.stringify(Own);
JSON.stringify(rewritten);
JSON.stringify(() => {});
JSON.stringify(class {});
JSON.stringify(symbol);
JSON.stringify(unique);
JSON.stringify(Symbol('a'));
JSON.stringify(Symbol.for('a'));
JSON.stringify(Symbol.iterator);
JSON.stringify(pattern);
JSON.stringify(/a/);
JSON.stringify(maybe);
JSON.stringify(either);
JSON.stringify(mixed);
JSON.stringify(unknown);
JSON.stringify(cache);
JSON.stringify(shared);
JSON.stringify(nested);
JSON.stringify(infinite);
JSON.stringify(missing);
JSON.stringify(undefined);
JSON.stringify(void 0);
JSON.stringify(void callback());
JSON.stringify(NaN);
JSON.stringify(-Infinity);
JSON.stringify(1e999);
JSON.stringify(1);
JSON.stringify(null);
JSON.stringify(new Date());

// What holds them
JSON.stringify([map, [set], ...[big], undefined, NaN]);
JSON.stringify({ map, set: set, big: 1n, a: undefined, b: void 0, c: [undefined], d: { e: undefined } });
JSON.stringify({ a: (map), b: map as unknown, c: map!, d: <any>map });
JSON.stringify({ a: map, ...nested });
JSON.stringify({ a: map, [name]: 1 });
JSON.stringify({ a: map, ['b']: set, 1: big });
JSON.stringify({ a: map, a: set } as object);
JSON.stringify({ a: map, toJSON() { return 1; } });
JSON.stringify({ a: map, __proto__: null });
JSON.stringify({ a() {}, get b() { return map; }, c: function () {} });
JSON.stringify((map, set));
JSON.stringify(name ? map : set);
JSON.stringify({ rows: [{ value: shared }] });

// The replacer
JSON.stringify(map, null, 2);
JSON.stringify(map, undefined);
JSON.stringify(map, replacer);
JSON.stringify(map, (key, value) => value);
JSON.stringify({ a: map, b: set, 1: big }, ['a']);
JSON.stringify({ a: map, b: { a: set } }, ['b', 1 as never]);
JSON.stringify({ a: map, 1: big }, [1]);
JSON.stringify(map, []);
JSON.stringify(map, null, 2, 3 as never);
JSON.stringify(...([map] as [unknown]));

Response.json(map);
Response.json({ map }, { status: 200 });
Response.json(map, {}, 1 as never);
Response.error();
JSON['stringify'](map);
JSON?.stringify(map);
JSON.stringify?.(map);
JSON.parse(map as never);
(JSON).stringify(map);
globalThis.JSON.stringify(map);

/** @type {function(): void} */
let documented: any;
JSON.stringify(documented);

export function shadowed(JSON: { stringify(value: unknown): string }) {
  return JSON.stringify(map);
}

export function typed<T extends Set<string>, U>(value: T, other: U, call: Function, optional?: Map<string, string>) {
  return [JSON.stringify(value), JSON.stringify(other), JSON.stringify(call), JSON.stringify(optional)];
}
const again = { shared };
JSON.stringify({ again, shared });
const a = { get self() { return a; } };
JSON.stringify(a);
export { generic };
