export {};
declare const items: number[];
declare const more: readonly number[];
declare const set: Set<number>;
declare const iterable: Iterable<number>;
declare const text: string;
declare const textOrItems: string | number[];
declare const anything: any;
declare const promises: Promise<number>[];
declare function use(...values: unknown[]): any;

new Set([...items, ...more]);
new Set([...items, ...set]);
new Set([...set, ...set]);
new Set([...items, ...iterable]);
new Set([...items, ...use()]);
new Set([...use(), ...items]);
new Set([...items, ...text]);
new Set([...textOrItems, ...items]);
new Set([...anything, ...anything]);
new Set<number>([...items, ...more]);
new Uint8Array([...items, ...more]);
new Uint8Array([...items, ...more], 1 as never);
Array.from([...items, ...more, ...items]);
Array.from([...items, ...more], use);
Uint8Array.from([...items, ...more]);
new Map([...anything, ...anything]);
new WeakMap([...anything, ...items as any]);
new WeakSet([...anything, ...anything]);
Object.fromEntries([...anything, ...new Map([['a', 1]])]);
Promise.all([...promises, ...promises]);
Promise.race([...promises, ...promises]);
for (const item of [...items, ...more]) use(item);
for (const item of[...items, ...more]) use(item);
function* generate() {
	yield* [...items, ...more];
	yield*[...items, ...more];
	yield [...items, ...more];
}
new Set([...(items), ...(use(), more)]);
new Set([...items as number[], ...more!]);
new Set([/* a */ ...items, ...more]);
new Set([...items, ...more /* b */]);
new Set([...(/* c */ items), ...use(/* d */)]);
new Set([...['é😀'], ...['ñ', use('é😀')]]);
new Set([...'é😀', ...['ñ']]);
new Set([...set.values(), ...items]);
new Set([...set.values().toArray(), ...items]);
new Set([...items, ...[...more]]);
new Set([...items, ...String.raw`a` as any]);

// Something else
new Set([...items, 1]);
new Set([...items]);
new Set([, ...items, ...more]);
use([...items, ...more]);
const array = [...items, ...more];
new Set([...items, ...more] as number[]);
{
	class Set { constructor(values: unknown) {} }
	new Set([...set, ...set]);
}
