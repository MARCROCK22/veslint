declare const array: number[];
declare const record: Record<string, number>;
declare const object: { items: number[]; read(...all: unknown[]): number[]; next?: { items: number[] } };
declare const iterator: IteratorObject<number>;
declare const flag: boolean;
declare const fn: (value: number) => number;
declare function use(...all: unknown[]): void;
declare function get(...all: unknown[]): number[];

for (const x of flag ? array : []) use(x);
for (const x of array ?? []) use(x);
for (const x of [...array].toSorted((a, b) => a - b)) use('ñ 😀', x);
for (const x of object.next?.items ?? []) use(x);
for (const x of Object.entries({ ...record })) use(x);
for (const x of get(array[0])) use(x);
for (const x of get(1 + 1)) use(x);
for (const x of get([array[0]])) use(x);
for (const x of get([, 1])) use(x);
for (const x of get(() => 1)) use(x);
for (const x of object['items']) use(x);
for (const x of iterator.map(fn)) use(x);
for (const x of array.values().filter(Boolean)) use(x);
for (const x of new Set(array)) use(x);
for (const x of `a${flag}`) use(x);
async function run() {
  for await (const x of flag ? array : []) use(x);
  for (const x of await get()) use(x);
}
for (const x of (flag ? array : []) as number[]) use(x, run);
for (const x of get(object.read(1))) use(x);
for (const x of get(...array)) use(x);

// Not reported.
for (const x of array) use(x);
for (const x of object.items) use(x);
for (const x of object.read().slice(1)) use(x);
for (const x of get(array, object.items, 'a', `b${flag}`, this, get(), object.read())) use(x);
for (const x of get([array, 1, 'a'])) use(x);
for (const x of [1, flag ? 1 : 2, ...array]) use(x);
for (const x of 'text') use(x);
for (const x of `text`) use(x);
for (const x of array.map((value) => value + 1)) use(x);
for (const x of array.filter((value) => value > 1).map(fn)) use(x);
for (const x of (array as number[])) use(x);
for (const x of array!) use(x);
for (const x of Object.keys(record)) use(x);
for (const x in flag ? array : []) use(x);
