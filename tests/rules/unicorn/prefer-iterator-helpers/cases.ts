export {};
declare const map: Map<string, number>;
declare const items: number[];
declare const iterator: IteratorObject<number>;
declare const maybe: IteratorObject<number> | undefined;
declare const iterable: Iterable<number>;
declare const text: string;
declare const anything: any;
declare const count: number;
declare function use(...values: unknown[]): any;

[...map.values()].find(x => x > 1);
[...map.keys()].some((x, i) => x === String(i));
use([...map.entries()].every(([, x]) => x), 'é😀', [...text.matchAll(/é😀/g)].forEach(x => use(x)));
[...iterator].reduce((sum, x) => sum + x);
[...iterator].reduce((sum, x, i) => sum + x + i, 0);
Array.from(iterator).find(x => x);
Array.from<number>(iterator).find(x => x);
Array.from(map.values()).some(function (x) { return x > 1; });
[...iterator.map(x => x)].find(x => x);
[...maybe!].find(x => x);
[...iterable].find(x => x);
[...items].find(x => x);
[...items.values()].find(x => x);
[...map].find(x => x);
[...anything].find(x => x);
[...anything.values()].find(x => x);
[.../* a */ iterator].find(x => x);
[...(/* a */ iterator)].find(x => x);
use();
[...iterator].find(x => x)
use()
Array.from({values: () => items.values()}.values()).find(x => x)
if (count) [...iterator].find(x => x);
const found = typeof[...iterator].find(x => x);
[...anything?.values()].find(x => x);

// Callbacks
[...iterator].find((x, i, array) => array.length);
[...iterator].find((...values) => values[2]);
[...iterator].find(function () { return arguments[2]; });
[...iterator].find(() => arguments[2]);
[...iterator].reduce((sum, x, i, array) => array.length);
[...iterator].find(use);
function two(x: number, i: number) { return x === i; }
function three(x: number, i: number, array: number[]) { return array.length > 0; }
function overloaded(x: number, i: number, array: number[]): boolean;
function overloaded(x: number): boolean;
function overloaded(x: number) { return true; }
const arrow = (x: number) => x > 0;
const wrapped = ((x: number) => x > 0) as (x: number) => boolean;
let mutable = (x: number) => x > 0;
let reassigned = (x: number) => x > 0;
reassigned = arrow;
[...iterator].find(two);
[...iterator].find(three);
[...iterator].find(overloaded);
[...iterator].find(arrow);
[...iterator].find(wrapped);
[...iterator].find(mutable);
[...iterator].find(reassigned);
[...iterator].find(arrow as any);
[...iterator].find(Boolean);
[...iterator].find(anything.callback);
[...iterator].find(async x => x);
[...iterator].find(x => x, anything);
[...iterator]?.find(x => x);
[...iterator].find?.(x => x);
[...iterator].map(x => x);

// Slices
iterator.toArray().slice(1);
iterator.toArray().slice(1, 3);
iterator.toArray().slice(0, 3);
iterator.toArray().slice(3, 1);
iterator.toArray().slice(0);
iterator.toArray().slice(-1);
iterator.toArray().slice(1.5);
iterator.toArray().slice();
iterator.toArray().slice(count);
iterator.toArray().slice(0, undefined);
iterator.toArray().slice(2 ** 3, 0x10);
const constant = 5;
iterator.toArray().slice(constant);
iterator.toArray().slice(constant, constant * 2);
anything.toArray().slice(1);
anything?.toArray().slice(1);
(anything?.toArray()).slice(1);
anything?.items.toArray().slice(1);
(anything?.items).toArray().slice(1);
[...iterator].slice(1);
[...anything].slice(1);
Array.from(map.values()).slice(1, 2);
Array.from({length: 3}).slice(1, 2);
iterator.toArray(/* a */).slice(1);
iterator/* a */.toArray().slice(1);
(iterator/* a */).toArray().slice(1);
iterator.toArray().slice(1).slice(2);
use();
[...iterator].slice(1)
use();
[...items.values()].slice(9007199254740991, 9007199254740992);
class Base { toArray() { return items; } }
class Derived extends Base { toArray() { return super.toArray().slice(1); } }
new (iterator.toArray().slice(1) as any)();
