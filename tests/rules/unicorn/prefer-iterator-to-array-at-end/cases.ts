export {};
declare const iterator: IteratorObject<number>;
declare const anything: any;
declare function use(...values: unknown[]): any;

iterator.toArray().map(x => x);
use(iterator.toArray().filter((x, i) => i), 'é😀', iterator.toArray().flatMap(x => ['é😀', x]));
iterator.toArray().map(x => x).filter(x => x);
iterator.toArray().map<string>(x => String(x));
iterator.toArray().flatMap<string>(x => [String(x)]);
iterator.toArray().flatMap<string, any>(x => [String(x)]);
iterator.toArray().flatMap(x => x);
iterator.toArray().flatMap(x => ([x] as number[])!);
iterator.toArray().flatMap(x => { return [x]; });
iterator.toArray().flatMap(x => { use(); return [x]; });
iterator.toArray().flatMap(function (x) { return [x]; });
iterator.toArray().flatMap(async x => [x]);
iterator.toArray().flatMap(function* (x) { return [x]; } as any);
iterator.toArray().map(async x => x);
iterator.toArray().map(use);
iterator.toArray().map((x, i, array) => array);
iterator.toArray().map((...values) => values);
iterator.toArray().map(function (x) { return arguments; });
iterator.toArray().map(() => arguments);
iterator.toArray().map((x => x) as any);
iterator.toArray().map(x => x, anything);
iterator.toArray()?.map(x => x);
iterator.toArray!().map(x => x);
iterator.toArray()!.map(x => x);
anything?.toArray().map((x: any) => x);
(anything?.toArray()).map((x: any) => x);
(anything?.items).toArray().map((x: any) => x);
(iterator.toArray()).map(x => x);
(iterator.toArray().map)(x => x);
iterator.toArray() /* a */ .map(x => x);
iterator.toArray(/* a */).map(x => x);
iterator.toArray().map /* a */ (x => x /* b */,);
iterator.toArray().map(x => x,);
(iterator as any).toArray().map((x: any) => x);
(use() ? iterator : anything).toArray().map((x: any) => x);
use()
(function* () { yield 1; }().toArray()).map(x => x)
new anything.Iterator().toArray().map((x: any) => x);
new anything.Iterator.toArray().map((x: any) => x);

// Not an iterator
class Vector { toArray() { return [1]; } }
const vector = new Vector();
vector.toArray().map(x => x);
new Vector().toArray().map(x => x);
const literal = {toArray: () => [1]};
literal.toArray().map(x => x);
({toArray: () => [1]}).toArray().map(x => x);
const sliced = anything.slice(1);
sliced.toArray().map((x: any) => x);
const values = [1].values();
values.toArray().map(x => x);
