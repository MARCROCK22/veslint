export {};
declare const records: { name: string; label?: string; active: boolean; count: number; flag: boolean | null; nested?: { on: boolean } }[];
declare const items: any, method: any, log: (...values: unknown[]) => void;
declare const bits: (0 | 1)[], flags: (boolean | undefined)[], numbers: number[], typedArray: Uint8Array, mixed: number[] | string[];

// Both casts, in every method.
records.filter(record => !!record.name);
records.filter(record => Boolean(record.name));
records.every(record => !!record.name);
records.every(record => Boolean(record.active));
records.find(record => !!record.name);
records.findLast(record => Boolean(record.count));
records.findIndex(record => !!record.name);
records.findLastIndex(record => Boolean(record.name));
records.some(record => !!record.name);
records.some(record => Boolean(record.name));
records.map(record => !!record.name);
records.forEach(record => Boolean(record.name));
items.filter(item => !!item.name);
items.some(item => !!item.name);
items.find(item => !!item.name);
items.findIndex(item => Boolean(item.name));
items.findIndex(item => Boolean(item.name > 0));
[1, 2].find(value => !!value);
[1, 2].find(value => Boolean(value + 1));

// The call.
records?.some(record => !!record.name);
records.some?.(record => !!record.name);
records['some'](record => !!record.name);
records[`some`](record => !!record.name);
records[method](record => !!record.name);
records.some(record => !!record.name, items);
records.some(record => !!record.name, items, items);
records.some(items, record => !!record.name);
records.some(...items, record => !!record.name);
records.some(record => !!record.name, ...items);
some(record => !!record.name);
new records.some(record => !!record.name);
(records as any).some(record => !!record.name);
records!.some(record => !!record.name);
records.some((record => !!record.name));
records.some((record => !!record.name) as any);
bits.filter<1>(value => !!value);
bits.filter<1>(value => !!(value === 1));
bits.some<1>(value => !!(value === 1));

// The callback.
records.some(async record => !!record.name);
records.some(function* (record) { return !!record.name; });
records.some(function (record) { return !!record.name; });
records.some(record => { return Boolean(record.name); });
records.some(record => { return!!record.name; });
records.some(record => { if (record.active) { return !!record.name; } return Boolean(record.count); });
records.some(record => { function read() { return !!record.name; } return read(); });
records.some(record => { return; });
records.filter(record => { log(record); return !!record.name; });
records.filter(record => { if (record.active) { return false; } return !!record.active; });
records.some((record): boolean => !!record.name);
records.some((record): boolean => !!(record.count > 0));
records.some((record): boolean => Boolean(record.active));
records.some((record): boolean => !!items.a);
items.filter((item): item is 'one' => !!(item === 'one'));
items.filter((item: any): boolean => !!(item.a ? (item.b > 0) as unknown : false));
records.some(/** @returns {boolean} */ record => !!record.name);
records.some(/** @type {(record: any) => boolean} */ (record => !!record.name));
records.some(record => /** @type {boolean} */ (!!record.name));
records.some(({ name }) => !!name);
records.some(({ name }) => Boolean(name));
numbers.some(value => Boolean(value));
numbers.some((value, index) => Boolean(index));
numbers.some((value = 1) => Boolean(value));
numbers.some(value => { log(value); return Boolean(value); });
numbers.filter(value => !!value);
[() => false].some(Boolean => !!Boolean(Boolean as any));

// The cast.
records.some(record => !record.name);
records.some(record => !!!record.name);
records.some(record => !(!record.name));
records.some(record => !/* keep */!record.name);
records.some(record => !!(record.name /* keep */));
records.some(record => !!(record.name) /* after */);
records.some(record => Boolean());
records.some(record => Boolean(record.name, 1));
records.some(record => Boolean(...record.name));
records.some(record => Boolean?.(record.name));
records.some(record => new Boolean(record.name));
records.some(record => globalThis.Boolean(record.name));
records.some(record => Boolean<string>(record.name));
records.some(record => (!!record.name) as boolean);
records.some(record => !!(!record.name as unknown));
records.some(record => { const Boolean = String; return Boolean(record.name); });
records.some(record => { const Boolean = String; return !!record.name; });

// The new text.
records.some(record => !!({ name: record.name }));
records.some(record => !!({ name: record.name }).name);
records.some(record => !!(log(record), record.name));
records.some(record => { return !!(log(record), record.name); });
records.some(record => !!(items.a = record.name));
records.some(record => !!(record.name || record.active));
records.some(record => Boolean(record.count > 1 ? record.name : record.active));
records.some(record => !!((record.name)));
records.some(record => { return typeof!!record.name ? !!record.name : 1; });
for (let on = records.some(record => !!('name' in record)); on; ) {}
for (let on = records.some(record => Boolean('é' in record)); on; ) {}

// Values that can be null, undefined or void.
records.some(record => !!record.label);
records.some(record => !!record.flag);
records.some(record => !!record.nested?.on);
records.some(record => !!(record.nested?.on ?? false));
records.some(record => !!(record.nested?.on || false));
records.some(record => !!(record.active && record.nested?.on));
records.some(record => !!(record.nested?.on && record.active));
records.some(record => !!(record.active ? record.nested?.on : 1));
records.some(record => !!(1, record.nested?.on));
records.some(record => !!record.nested!.on);
items.some(item => !!item?.name);
items.some(item => !!(item?.name)!);
items.some(item => !!(item?.name).other);
items.some(item => !!item.a?.b.c());
records.some(record => !!log(record));
flags.filter(flag => !!flag);
flags.filter(flag => !!flag!);
function keep<T extends string | null, U extends string, V>(a: T[], b: U[], c: V[], d: (U | T)[]) {
	return [a.some(value => !!value), b.some(value => !!value), c.some(value => !!value), d.some(value => !!value)];
}

// The receiver.
typedArray.find(value => !!value);
typedArray.findIndex(value => !!value);
typedArray.findIndex(value => !!(value > 0));
typedArray.findLast(value => !!value);
typedArray.some(value => !!value);
typedArray.filter(value => !!value);
new Set([1]).some(value => !!value);
new Map().filter(value => !!value);
({ some(predicate: (value: number) => unknown) { return predicate(1) === true; } }).some(value => !!value);
const collection = { filter(predicate: (value: number) => unknown) { return predicate(1); } };
collection.filter(value => !!value);
class Rows extends Array<string> { some(predicate: any): boolean { return true; } }
new Rows().some(value => !!value);
new Rows().filter(value => !!value);
mixed.some(value => !!value);
'abc'.some(value => !!value);

// Predicates TypeScript infers.
bits.filter(value => !!value);
bits.filter(value => !!(value === 1));
bits.filter(value => Boolean(value === 1));
bits.every(value => !!value);
bits.some(value => Boolean(value === 1));
bits.find(value => Boolean(value === 1));
bits.filter(value => { if (value === 0) { throw new Error(); } return !!(value !== 1); });
const ones: 1[] = bits.filter(value => !!value);
if (bits.every(value => !!value)) { log(bits); }
numbers.filter(value => Boolean(value > 1));
numbers.findLastIndex(value => { log(value); return Boolean(value > 1); });
