export {};
declare const items: number[];
declare const entries: [string, number][];
declare const objects: [object, number][];
declare const record: Record<string, string>;
declare const key: string;
declare function use(...values: unknown[]): any;

const set = new Set();
for (const item of items) set.add(item);
const typed = new Set<number>()
for (let item of items) {
	typed.add(item)
}
(use as any)()
let weakSet = new WeakSet;
for (const item of objects) { weakSet.add(item) }
[1].map(use)
var map = new Map< string , number >();
for (const [name, value] of (entries)) { map.set(name, value); } use();
const weakMap = new WeakMap();
for (const [object, value] of objects!) weakMap.set(object, value);
const parameters = new URLSearchParams();
for (const [name, value] of Object.entries(record)) parameters.append(name, value);
const parameters2 = new URLSearchParams();
for (const [name, value] of Object.entries((record as any))) { parameters2.set(name, value); }
const emoji = new Set(); /* é😀 */ for (const ñ of ['é😀']) { emoji.add(ñ); }
const emoji2 = new Set(); for (const ñ of ['é😀']) { emoji2.add(ñ); } use('é😀');
const withComment = new Set();
for (const item of items) {
	// kept
	withComment.add(item);
}
const annotated: Set<number> = new Set();
for (const item of items) annotated.add(item);

// Read by a function that can run during the loop
const nested = new Set<number>();
for (const item of items.filter(item => !nested.has(item))) nested.add(item);
const hoisted = new Set();
for (const item of values()) hoisted.add(item);
function values() { return [hoisted.size]; }
function later() {
	const seen = new Set();
	for (const item of items) seen.add(item);
	return () => seen;
}
const before = () => early.size;
const early = new Set();
for (const item of items) early.add(item);
switch (key) {
	case 'a':
		const inCase = new Set();
		for (const item of items) inCase.add(item);
}

// Sources the constructor would read in another way
const constantPair = [['a', 1], use()] as const;
const unsafe1 = new Map();
for (const [name, value] of constantPair) unsafe1.set(name, value);
const unsafe2 = new Set();
for (const item of {[Symbol.iterator]: use} as any) unsafe2.add(item);
const safe2 = new Map();
for (const [name, value] of [['a', 1], ['b', 2]]) safe2.set(name, value);
const unsafe3 = new Map();
for (const [name, value] of [...entries]) unsafe3.set(name, value);

// Something else
const other1 = new Set(), second = 1;
for (const item of items) other1.add(item);
const other2 = new Set();
for (const item of items) { use(); other2.add(item); }
const other3 = new Set();
for (const item of items) other3.add(use(item));
const other4 = new Set();
for (const item of items) other4.delete(item);
const other5 = new Map();
for (const [name, value] of entries) other5.set(value, name);
const other6 = new Map();
for (const [name, value, extra] of entries as any) other6.set(name, value);
const other7 = new Set();
for (const other7 of items as any) other7.add(other7);
const other8 = new Set();
for (const item of [other8]) other8.add(item);
const other9 = new Set([1]);
for (const item of items) other9.add(item);
const other10 = new Set();
for (var item of items) other10.add(item);
const other11 = new Set();
for (const item of items) other11?.add(item);
const other12 = new Set();
for (const item of items) set.add(item);
const other13 = new Map();
for (const [name = 'a', value] of entries) other13.set(name, value);
export const other14 = new Set();
for (const item of items) other14.add(item);
async function asynchronous() {
	const other15 = new Set();
	for await (const item of items) other15.add(item);
}

new URLSearchParams(Object.entries(record));
new URLSearchParams(Object.entries((record as Record<string, string>)));
new URLSearchParams((Object.entries(record)));
new URLSearchParams(Object.entries(/* kept */ record));
new URLSearchParams(Object.entries({a: '1'}));
new URLSearchParams(Object.entries({[key]: '1'}));
new URLSearchParams(Object.entries(['a']));
new URLSearchParams(Object.entries(new Map() as any));
new URLSearchParams(Object?.entries(record));
new URLSearchParams(Object.entries(record), 1 as never);
const constantArray = ['a', 'b'];
new URLSearchParams(Object.entries(constantArray));
const constantRecord = {a: 'b'};
new URLSearchParams(Object.entries(constantRecord));
