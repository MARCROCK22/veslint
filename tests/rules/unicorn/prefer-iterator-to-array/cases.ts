export {};
declare const map: Map<string, number>;
declare const items: number[];
declare const text: string;
declare function use(...values: unknown[]): any;

const values = [...map.values()];
use([...map.keys()], [...map.entries()], [...text.matchAll(/a/g)]);
use([...Iterator.from(items)], [...Iterator.concat(items, items)], [...(Iterator as any).concat()]);
use([...map.values().map(x => x)], [...Iterator.from(items).filter(Boolean).take(2)]);
use([...items.map(x => x)], [...items], [...map], [...text]);
use([...map.values(), 1], [1, ...map.values()]);
use([...map!.values()], [...(map as any).values()], [...map.values()!], [...map.values() as any]);
use([...map?.values()], [...(use() ? map : map).values()], [...(map.values())]);
use([/* a */ ...map.values()], [...map.values(/* b */)], [...map.values() /* c */]);
use([...Iterator.from(['é😀', /* ñ */ 'b'])], 'é😀', [...Iterator.from(items)]);
use([...map.values()].length, [...Iterator.from(items)][0], [...Iterator.from(items)]!);
use({...[...Iterator.from(items)]}, ...[...map.values()], [...[...map.values()]]);
new Set([...map.values()]);
new Map([...map.entries()]);
new Uint8Array([...map.values()], 1 as never);
Array.from([...map.values()], use);
Promise.all([...map.values()]);
Object.fromEntries([...map.entries()]);
use(new Set([...map.values()] as number[]));
for (const value of [...map.values()]) use(value);
for (const [value] of [[...map.values()]]) use(value);
new [...Iterator.from(items)].constructor(3 as never);
function keywords() {
	if (use()) return[...Iterator.from(items)];
	return typeof[...Iterator.from(items)];
}
function* generate() {
	yield* [...map.values()];
	yield [...map.values()];
	yield[...Iterator.from(items)];
}
async function wait() {
	await[...Iterator.from(items)];
}
[...function () { return items; }().values()];
[...{values: () => items.values()}.values()];
