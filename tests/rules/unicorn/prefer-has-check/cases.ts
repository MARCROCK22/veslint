export {};
declare const key: string;
declare const map: Map<string, object>;
declare const texts: Map<string, string>;
declare const maybe: Map<string, object | undefined>;
declare const nullable: Map<string, object | null>;
declare const parameters: URLSearchParams;
declare const weak: WeakMap<object, number[]>;
declare const readonlyMap: ReadonlyMap<string, () => void>;

// null-sentinel collections
parameters.get(key) !== null;
null === parameters.get(key);
parameters.get(key) != undefined;
parameters.get(key) == void 0;
parameters.get(key) !== undefined;
(parameters.get('é😀') as string | null) !== null;
new Headers().get(key) === null;
!(new FormData().get((key, 'b')) === null);
declare const either: Headers | FormData;
either.get(key) !== null;
declare const mixed: Headers | Map<string, object>;
mixed.get(key) !== null;
const own = new URLSearchParams();
own.get(key) /* comment */ !== null;
own.get(key) !== null /* after */;

// Maps
map.get(key) !== undefined;
map.get(key) === undefined;
map.get(key) != null;
map.get(key) == undefined;
map.get(key) !== null;
map.get(key)! !== undefined;
undefined !== map.get(key);
void 0 === (map.get(key) as object);
map.get(key) !== void 1;
texts.get(key) !== undefined;
texts.get(key) != null;
maybe.get(key) !== undefined;
nullable.get(key) !== undefined;
nullable.get(key) != undefined;
nullable.get(key) != null;
weak.get({}) !== undefined;
(key ? map : map).get(key) !== undefined;
map?.get(key) !== undefined;
map.get?.(key) !== undefined;
map['get'](key) !== undefined;
new Map<string, number>().get(key) === undefined;
new Map([[key, {}]]).get(key) === undefined;
new Map([[key, 1 > 2 ? 1 : undefined]]).get(key) === undefined;
new Map<string, number>(Object.entries({a: 1})).get(key) === undefined;
const same = map.get(key) === map.get('b');

// Truthiness
if (map.get(key)) {}
if (!weak.get({})) {}
if (texts.get(key)) {}
if (readonlyMap.get(key) && key) {}
const boolean = Boolean(weak.get({}));
const doubled = !!weak.get({});
const conditional = weak.get({}) ? 1 : 2;
while (weak.get({})) break;
const value = weak.get({}) || [];
const value2 = weak.get({}) ?? [];
if (new Map([[key, 'a']]).get(key)) {}
if (new Map([[key, '']]).get(key)) {}
if (new Map([[key, /a/]]).get(key)) {}

// The types of the values
type Alias = Map<string, 'a' | 'b'>;
declare const alias: Alias;
if (alias.get(key)) {}
declare const literals: Map<string, 'a' | ''>;
if (literals.get(key)) {}
declare const numbers: Map<string, 1 | 2 | -1>;
if (numbers.get(key)) {}
declare const zero: Map<string, 0 | 1>;
if (zero.get(key)) {}
declare const bigints: Map<string, 1n | -2n>;
if (bigints.get(key)) {}
declare const bigintZero: Map<string, 0n>;
if (bigintZero.get(key)) {}
declare const symbols: Map<string, symbol>;
if (symbols.get(key)) {}
declare const trues: Map<string, true>;
if (trues.get(key)) {}
declare const booleans: Map<string, boolean>;
if (booleans.get(key)) {}
booleans.get(key) !== undefined;
declare const constructors: Map<string, new () => Date>;
if (constructors.get(key)) {}
declare const dates: Map<string, Date>;
if (dates.get(key)) {}
dates.get(key) !== undefined;
declare const tuples: Map<string, [1]>;
if (tuples.get(key)) {}
declare const anys: Map<string, any>;
anys.get(key) !== undefined;
declare const unknowns: Map<string, unknown>;
unknowns.get(key) !== undefined;
declare const nevers: Map<string, never>;
nevers.get(key) !== undefined;
if (nevers.get(key)) {}
declare const voids: Map<string, void>;
voids.get(key) !== undefined;
enum Color { Red, Green = 'green' }
declare const colors: Map<string, Color>;
colors.get(key) !== undefined;
if (colors.get(key)) {}
declare const green: Map<string, Color.Green>;
if (green.get(key)) {}
declare const unionOfMaps: Map<string, object> | ReadonlyMap<string, string[]>;
if (unionOfMaps.get(key)) {}
declare const unionWithNever: Map<string, never> | Map<string, string[]>;
if (unionWithNever.get(key)) {}
declare const unionOrUndefined: Map<string, object> | undefined;
unionOrUndefined!.get(key) !== undefined;
declare const branded: Map<string, string[]> & {brand: true};
if (branded.get(key)) {}
class Extended extends Map<string, object> {}
declare const extended: Extended;
extended.get(key) !== undefined;
new Extended().get(key) !== undefined;

function generic<T, U extends object, V extends string | undefined, W extends 'a' | 'b'>(
	a: Map<string, T>, b: Map<string, U>, d: Map<string, V>, e: Map<string, W>, f: Map<string, NonNullable<T>>, g: Map<string, T[]>,
) {
	a.get(key) !== undefined;
	b.get(key) !== undefined;
	if (b.get(key)) {}
	d.get(key) !== undefined;
	e.get(key) !== undefined;
	if (e.get(key)) {}
	f.get(key) !== undefined;
	if (g.get(key)) {}
}
function shadowed(undefined: unknown) {
	return map.get(key) !== undefined;
}
namespace Own {
	interface Map<K, V> { get(key: K): V | undefined }
	declare const map: Map<string, object>;
	map.get(key) !== undefined;
}
function text() {
	return(map).get(key) !== undefined;
}
function text2() {
	return!(map.get(key) === undefined);
}
typeof(map.get(key) === undefined);
key
null !== (parameters).get(key)
key
undefined === (map).get(key)
map.get(/* a */ key) !== undefined;
if (map.get(/* a */ key)) {}
map.get(map.get(key) !== undefined ? 'a' : 'b') !== undefined;
new (map.get(key) !== undefined ? Date : Map)();
map.get(key) !== undefined !== true;
(map.get(key) !== undefined).toString();
