declare const array: string[];
declare const objects: readonly { ñ: number }[];
declare const typed: Uint8Array;
declare const map: Map<string, number>;
declare const maybe: string[] | undefined;
declare const anything: any;
declare function use(...values: unknown[]): void;

for (const [, value] of array.entries()) use(value);
for (const [index, value] of array.entries()) use(value);
for (const [index, value] of array.entries()) use(index);
for (const [index] of array.entries()) use(index);
for (const [index, ] of array.entries()) use(index);
for (let [index, value] of array.entries()) value += '😀';
for (const [, { ñ }] of objects.entries()) use(ñ);
for (const [, [first]] of array.entries()) use(first);
for (const [index, value] of typed.entries()) use(value);
for (const [index, value] of (array).entries()) use(value);
for (const [index, value] of (array as string[]).entries()) use(value);
for (const [index, value] of ['a', 'b'].entries()) use(value);
for (const[index, value]of['a', 'b'].entries()) use(value);
for (const[index, value]of['a', 'b'].entries()) use(index);
for (const [index, value] of array.map(item => item).entries()) use(value);
for (const [index, value] of (maybe ?? []).entries()) { use(() => value); }
for (const [/* keep */ index, value] of array.entries()) use(value);
for (const [index, /* keep */ value] of array.entries()) use(index);
for (const [index, value] of array/* keep */.entries()) use(value);
for (const [index, value] of array.entries(/* keep */)) use(index);
for (const [index, value] of (/* keep */ array).entries()) use(value);
for (const [index, { ñ: /* keep */ value }] of objects.entries()) use(value);

// Not reported.
for (const [index, value] of array.entries()) use(index, value);
for (const [index, value] of array.entries()) use();
for (const [] of array.entries()) use();
for (const [,] of array.entries()) use();
for (const [, value = 'a'] of array.entries()) use(value);
for (const [, ...rest] of array.entries()) use(rest);
for (const [...rest] of array.entries()) use(rest);
for (const [index = 1] of array.entries()) use(index);
for (const [index, value, third] of array.entries() as unknown as Iterable<string[]>) use(value, third);
for (const entry of array.entries()) use(entry);
for (var [index, value] of array.entries()) use(value);
for (const [index, value] of map.entries()) use(value);
for (const [index, value] of anything.entries()) use(value);
for (const [index, value] of maybe!.entries()) use(value);
for (const [index, value] of array.entries()) eval('index');
for (const [index, value] of array.entries()) use(eval('index'), value);
for (const [, value] of array.entries()) use(eval('index'), value);
for (const [index, value = index] of array.entries()) use();
for (const [index, { [index]: value }] of array.entries()) use(value);
for (const [index, value] of Object.entries(objects)) use(value);
for (const [index, value] of array.entries?.()) use(value);
async function asynchronous() {
  for await (const [index, value] of array.entries()) use(value);
}
let index;
let value;
for ([index, value] of array.entries()) use(value);
use(asynchronous, index);
