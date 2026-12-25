export {};
declare function use(...values: unknown[]): void;
declare let outer: unknown;
declare const values: number[];

for (const value of ['ñ', '😀']) use(value);
for (const value of [1, 2]) { use(value); }
for (let value of ([1, 2])) use(value);
for (var value of [1, 2] as const) { use(value); }
for (outer of <number[]>[1, 2]) use(outer);
for (const value of [1, 2] satisfies number[]) use(value);
for (const value of ([1, 2] as number[])!) use(value);
for (const { a } of [{ a: 1 }, { a: 2 }]) (use(a));
for (const value of /* é */ [1, 2,]) { /* 😀 */ use(value); }
for (const value of [[1, 2], [3, 4]]) for (const inner of value) use(inner);
for (const value of [[1, 2], [3, 4]]) {
  use(value.map(item => {
    for (const other of [1, item]) use(other);
  }));
}
async function run() {
  for (const value of [1, 2]) await use(value);
  for await (const value of [1, 2]) use(value);
  for (using value of [new DisposableStack(), new DisposableStack()]) use(value);
  for (await using value of [new AsyncDisposableStack(), new AsyncDisposableStack()]) use(value);
}

// Not reported.
for (const value of [1]) use(value);
for (const value of [1, 2, 3]) use(value);
for (const value of [1, ,]) use(value);
for (const value of [, 1]) use(value);
for (const value of [1, ...values]) use(value);
for (const value of values) use(value);
for (const value of [1, 2]) { use(value); use(1); }
for (const value of [1, 2]) { }
for (const value of [1, 2]);
for (const value of [1, 2]) if (value) use(value);
for (const value of [1, 2]) { const other = value; }
for (const value in [1, 2]) use(value);
for (const value of [1, 2].values()) use(value);
export { run };
