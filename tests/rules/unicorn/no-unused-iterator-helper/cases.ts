export {};
declare const map: Map<string, number>;
declare const items: number[];
declare const iterator: IteratorObject<number>;
declare const maybe: IteratorObject<number> | undefined;
declare const plain: Iterator<number>;
declare const iterable: Iterable<number>;
declare const text: string;
declare const anything: any;
declare function use(...values: unknown[]): any;

iterator.map(x => x);
iterator.filter(x => x);
map.values().map(x => use(x));
map.values().take(1); map.values().drop(1); map.values().flatMap(x => [x]);
void iterator.map(x => x);
void (iterator.map(x => x), 1);
use('é😀'), text.matchAll(/é😀/g).map(x => x);
/* é😀 */ text.matchAll(/é😀/g).map(x => x);
iterator.map(x => x).filter(x => x).map(x => x);
iterator.map(x => x).toArray();
iterator.map(x => x).forEach(use);
items.map(x => x);
items.values().map(x => x);
iterable.map(x => x);
plain.map(x => x);
(plain as any).map(x => x);
anything.map(x => x);
anything.values().map((x: any) => x);
anything['values']().map((x: any) => x);
maybe?.map(x => x);
maybe!.map(x => x);
iterator.map(x => x)!;
iterator.map(x => x) as any;
(iterator.map(x => x) satisfies unknown);
<any>iterator.map(x => x);
iterator.map<number>(x => x);
iterator.map(x => x, 1 as never);
iterator.map(...[use]);
iterator.map();
iterator?.map?.(x => x);
iterator['map'](x => x);
(iterator).map(use);
await_();
async function await_() {
	await iterator.map(x => x);
	void await iterator.map(x => x);
	(await iterator.map(x => x)) as any;
	return iterator.map(x => x);
}
for (iterator.map(x => x); use(); iterator.drop(1)) {}
for (; iterator.map(x => x);) {}
if (iterator.map(x => x)) {}
use() && iterator.map(x => x);
const arrow = () => iterator.map(x => x);
function* generate() { yield 1; }
async function* generateAsync() { yield 1; }
generate().map(x => x);
generateAsync().map((x: any) => x);
const alias = generate;
alias().map(x => x);
Iterator.from(items).map(x => x);
globalThis.Iterator.from(items).map(x => x);
const constant = map.values();
constant.map(x => x);
let mutable = map.values();
mutable.map(x => x);
{
	const Iterator = {from: (values: number[]) => values};
	Iterator.from(items).map(x => x);
}
(anything as Iterator<number> | number[] | undefined)!.map(use);
(anything as Iterator<number> | number[]).map(use);
(anything as Iterator<number> | undefined)!.map(use);
(anything as Iterator<number> | string | undefined)!.map(use);
(anything as Iterator<number> | Map<string, number>).map(use);
(anything as number[] | undefined)!.map(use);
(undeclared as Iterator<number> | number[] | undefined)!.map(use);
