declare const array: number[];
declare const maybe: number[] | undefined;
declare const set: Set<number> & { map(fn: (x: number) => number): number[] };
declare const iterator: IteratorObject<number>;
declare const anything: any;
declare const mapped: { map(fn: (x: number) => number): Map<number, number> };
declare const fn: (value: number) => number;
declare function use(...all: unknown[]): void;

for (const x of array.map((value) => value + 1)) use(x);
for (const x of array.filter((value) => value > 0)) use(x);
for (const x of array.map(fn).filter(Boolean)) use(x);
for (const x of (array.map(fn) as number[])) use(x);
for (const x of (array.map(fn))!) use(x);
for (const x of [1, 2].map(fn, undefined)) use('ñ 😀', x);
for (const x of anything.map(fn)) use(x);
async function run() {
  for await (const x of array.map(async (value) => value)) use(x);
}
for (const x of maybe!.filter(Boolean)) use(x, run);
for (const x of [...array].map(fn)) use(x);

// Not reported.
for (const x of array) use(x);
for (const x of array.map(fn).values()) use(x);
for (const x of array.flatMap(fn)) use(x);
for (const x of maybe?.map(fn) ?? []) use(x);
for (const x of iterator.map(fn)) use(x);
for (const x of array.values().map(fn)) use(x);
for (const x of set.map(fn)) use(x);
for (const x of mapped.map(fn)) use(x);
for (const x of array['map'](fn)) use(x);
for (const x of (array as any).map()) use(x);
for (const x in array.map(fn)) use(x);
for (const x of [array.map(fn)]) use(x);
array.map(fn).forEach(use);
