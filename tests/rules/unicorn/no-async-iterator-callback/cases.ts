// unicorn/no-async-iterator-callback

declare const iterator: IteratorObject<number, undefined, unknown>;
declare const iterable: Iterable<number>;
declare const generator: Generator<number>;
declare const asyncGenerator: AsyncGenerator<number>;
declare const array: number[];
declare const set: Set<number>;
declare const map: Map<string, number>;
declare const anything: any;
declare function check(value: number): Promise<boolean>;
declare function checkSync(value: number): boolean;
declare function either(value: number): boolean | Promise<boolean>;
declare function overloaded(value: string): boolean;
declare function overloaded(value: number): Promise<boolean>;
declare const checker: { check(value: number): Promise<boolean>; plain(value: number): boolean };
declare const thenable: (value: number) => PromiseLike<boolean>;

set.values().filter(async value => value);
set.values().forEach(async value => { await value; });
set.values().some(async value => value);
set.values().every(async value => value);
set.values().find(async value => value);
set.values().flatMap(async value => [value]);
set.values().map(async value => value);
set.values().reduce(async (a, b) => b);
set.values().take(1).filter(async value => value);
set.keys().filter(async function (value) { return value; });
map.entries().filter(async ([key]) => key);
map.values().drop(1).map(value => value).some(async value => value);
array.values().filter(async value => value);
array[Symbol.iterator]().filter(async value => value);
Iterator.from(iterable).filter(async value => value);
Iterator.from(iterable)?.filter(async value => value);
Iterator.from(iterable).filter?.(async value => value);
Iterator.from(iterable)['filter'](async value => value);
Iterator.from(iterable)[`forEach`](async value => {});
iterator.filter(async value => value);
generator.filter(async value => value);
asyncGenerator.filter(async value => value);
array.filter(async value => value);
anything.filter(async value => value);
anything.values().filter(async value => value);

// functions by name and by type
const named = async (value: number) => value > 1;
const plain = (value: number) => value > 1;
async function declared(value: number) { return value > 1; }
async function* streamed(value: number) {}
let replaced = async (value: number) => value > 1;
set.values().filter(named);
set.values().filter(plain);
set.values().filter(declared);
set.values().filter(streamed);
set.values().filter(replaced);
set.values().filter(check);
set.values().filter(checkSync);
set.values().filter(either);
set.values().filter(overloaded as any);
set.values().filter(overloaded);
set.values().filter(checker.check);
set.values().filter(checker.plain);
set.values().filter(checker.check.bind(checker));
set.values().filter(thenable);
set.values().filter(value => check(value));
set.values().filter(value => { return check(value); });
set.values().filter(value => anything(value));
set.values().filter((async value => value) as any);
set.values().filter((async value => value)!);
set.values().filter((named as any)!);
set.values().filter(async function* (value) {});
set.values().filter(...anything);
set.values().filter();
set.values().filter(anything);
set.values().filter(anything ? async value => value : plain);
set.values().find(Promise.resolve);
set.values().forEach(async function named2(value) {}, 1);

function generic<T extends Promise<boolean>, U extends (value: number) => Promise<boolean>, V>(one: (value: number) => T, two: U, three: (value: number) => V) {
	set.values().filter(one);
	set.values().filter(two);
	set.values().filter(three);
}
function* numbers() { yield 1; }
numbers().filter(async value => value);
const stored = set.values();
stored.filter(async value => value);
let changing = set.values();
changing.filter(async value => value);
