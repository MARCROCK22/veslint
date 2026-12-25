declare const array: number[];
declare const readonlyArray: readonly number[];
declare const tuple: [number, string];
declare const map: Map<string, number>;
declare const readonlyMap: ReadonlyMap<string, number>;
declare const set: Set<number>;
declare const typed: Uint8Array;
declare const form: FormData;
declare const mixed: number[] | Set<number>;
declare const wrong: number[] | Map<string, number>;
declare const maybe: number[] | undefined;
declare const anything: any;
declare const generic: { items: string[]; map: Map<number, number> };
declare const own: { values(): number[]; entries(): [number, number][] };
declare function use(...all: unknown[]): void;
const constant = new Map([[1, 2]]);
let variable = new Set([1]);
const alias = constant;
const parameters = new URLSearchParams('a=ñ😀');

for (const x of array.values()) use(x);
for (const x of readonlyArray.values()) use(x);
for (const x of tuple.values()) use(x);
for (const [key, value] of map.entries()) use(key, value);
for (const x of readonlyMap.entries()) use(x);
for (const x of set.values()) use(x);
for (const x of set.keys()) use(x);
for (const x of typed.values()) use(x);
for (const x of form.entries()) use(x);
for (const x of parameters.entries()) use(x);
for (const x of mixed.values()) use(x);
for (const x of constant.entries()) use(x);
for (const x of variable.values()) use(x);
for (const x of alias.entries()) use(x);
for (const x of generic.items.values()) use(x);
for (const x of generic.map.entries()) use(x);
for (const x of [1, 2].values()) use(x);
for (const x of new Array(3).values()) use(x);
for (const x of Array(3).values()) use(x);
for (const x of Array.from(set).values()) use(x);
for (const x of Uint8Array.of(1).values()) use(x);
for (const x of new Float64Array(2).values()) use(x);
for (const x of (anything as number[]).values()) use(x);
for (const x of (anything as readonly string[] | Set<string>).values()) use(x);
for (const x of (map as Map<string, number>)!.entries()) use(x);
for (const x of (<Set<number>>anything).keys()) use(x);
for (const x of (array satisfies number[]).values()) use(x);
use([...array.values()], new Map([...map.entries()]), Math.max(...set.values()));
use(new Set(array.values()), new Map(map.entries()), new Uint8Array(array.values()));
use(Array.from(array.values()), Array.from(array.values(), String), Uint8Array.from(set.keys()));
use(Object.fromEntries(map.entries()), Promise.all(array.values()), Promise.race(set.values()));
use([...array.values(/* keep */)], [...array /* keep */ .values()], [...(array).values()]);
use(new WeakSet((anything as object[]).values()));
function* generator<T extends number[]>(items: T, ...rest: number[]) {
  yield* array.values();
  yield* rest.values();
  yield* items.values();
  yield array.values();
}
async function run() {
  for await (const x of array.values()) use(x);
}

// Not reported.
for (const x of array.keys()) use(x);
for (const x of array.entries()) use(x);
for (const x of map.values()) use(x);
for (const x of map.keys()) use(x);
for (const x of set.entries()) use(x);
for (const x of wrong.values()) use(x);
for (const x of anything.values()) use(x);
for (const x of own.values()) use(x);
for (const x of maybe?.values() ?? []) use(x);
for (const x of Object.values(array)) use(x);
for (const x of array['values']()) use(x);
use(array.values(), Array.from(undefined as never, () => array.values()), new Map(map.entries(), 1 as never));
use(Array.fromAsync, { ...array.values() }, Promise.all(...[array.values()] as const));
use(generator, run, Promise.resolve(array.values()), new Foo(array.values()));
class Foo { constructor(public items: Iterable<number>) {} }
