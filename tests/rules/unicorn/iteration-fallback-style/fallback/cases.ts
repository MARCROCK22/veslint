declare const array: number[] | undefined;
declare const record: Record<string, number> | undefined;
declare const object: { items?: number[] };
declare const flag: boolean;
declare function get(): number[] | undefined;
declare function use(...all: unknown[]): void;

for (const x of array ?? []) use(x);
for (const x of array || []) {
  use('ñ 😀', x);
}
for (const x of Object.keys(record ?? {})) use(x);
for (const [key, value] of Object.entries(record || {})) {
  use(key, value);
}
for (const x of object.items ?? []) use(x);
for (const x in record ?? {}) use(x);
for (const x in array ?? {}) use(x);
for (const x of get() ?? []) use(x);
for (const x of (array ?? []) as number[]) use(x);
for (const x of array /* keep */ ?? []) use(x);
for (const x of (array!) ?? []) use(x);
for (const x of array ?? ([] as number[])) use(x);
for (const x of array ?? []) use(`a
b`, x);
if (flag) for (const x of array ?? []) use(x);
label: for (const x of array ?? []) { if (x) continue label; }
async function run() {
  for await (const x of array ?? []) use(x);
  if (flag) {
    for (const x of array ?? []) {
      // comment
      use(x);
    }
  }
}
use(run)
for (const x of array ?? [1]) use(x);
for (const x of array ?? {} as never) use(x);
for (const x of flag ? array! : []) use(x);
for (const x of Object.assign(record ?? {})) use(x);

if (array) for (const x of array) use(x);
if (array) {
  for (const x of array) use(x);
}
if (array) {
  for (const x of array) {
    use('ñ 😀', x);
  }
}
if (array != null) {
  for (const x of array) {
    use(x);
  }
}
if (null != object.items) {
  for (const x of object.items) use(x);
}
if (record) {
  for (const x of Object.values(record)) use(x);
}
if (record) {
  for (const x in record) use(x);
}
if (array) {
  // comment
  for (const x of array) use(x);
}
if (array) {
  for (const x of array!) use(x);
}
if (array !== null) {
  for (const x of array!) use(x);
}
if (array) {
  for (const x of array) use(x);
  use();
}
if (array) {
  for (const x of array) use(x);
} else {
  use();
}
if (flag) {
  for (const x of array!) use(x);
}
if (get()) {
  for (const x of get()!) use(x);
}
if (flag) use(); else if (array) {
  for (const x of array) use(x);
}
if (array) {
  for (const x of array) use(`a
b`, x);
}
