export {};
declare const object: Record<string, any>;
declare let mutable: Record<string, any>;
declare const nested: {a: Record<string, any>; b: Record<string, any>};
declare const key: string;
declare function use(...values: unknown[]): any;

for (const key of Object.keys(object)) use(object[key]);
for (const key of Object.keys(object)) { use(key, 'é😀', object[key], object[key]); }
for (let ñ of Object.keys(object)) { use(object[ñ]); }
for (const key of Object.keys((object))) use((object)[(key)]);
for (const key of Object.keys(object)) use((object as any)[key]);
for (const key of Object.keys(object)) use(key, (<any>object)[key], (<any>object)[key]);
for (const key of Object.keys(object)) use((object as any)[key], object[key]);
for (const key of Object.keys(object as any)) use((object as any)[key]);
for (const key of Object.keys(object /* a */ as any)) use((object as any)[key]);
for (const key of Object.keys(object!)) use(object![key]);
for (const key of Object.keys(nested.a)) use(nested.a[key]);
for (const key of Object.keys(nested.a)) use(nested.b[key]);
for (const key of Object.keys(nested['a'])) use(nested.a[key]);
for (const key of Object.keys(nested.a)) use(nested['a'][key]);
for (const key of Object.keys(object)) { const value = 1; use(value, object[key]); }
for (const key of Object.keys(object)) use(object[key], () => object[key]);
for (const key of Object.keys(object)) use(typeof(object)[key]);
for (const key of Object.keys(object)) { use(object[/* a */ key]); }
for (const key of Object.keys(object)) { use(object[key].a, object[key]?.b, object[key]!.c); }
for (const key of Object.keys(object)) { if (object[key]) break; }
for (const key of Object.keys(object)) { if (object[key]) { throw key; } }
for (const key of Object.keys(object)) { use(object[key]); use(); }
for (const key of Object.keys(object)) { use(); const other = object[key]; }
for (const key of Object.keys(mutable)) { use(mutable[key]); }
for (const key of Object.keys(object)) { type T = typeof key; use(object[key]); }

// Not a plain read of the value
for (const key of Object.keys(object)) object[key] = 1;
for (const key of Object.keys(object)) object[key]++;
for (const key of Object.keys(object)) delete object[key];
for (const key of Object.keys(object)) object[key]();
for (const key of Object.keys(object)) (object[key] as any)();
for (const key of Object.keys(object)) object[key]`a`;
for (const key of Object.keys(object)) use(object?.[key]);
for (const key of Object.keys(object)) { object.a = 1; use(object[key]); }
for (const key of Object.keys(mutable)) { mutable = {}; use(mutable[key]); }
for (let key of Object.keys(object)) { key = 'a'; use(object[key]); }
for (const key of Object.keys(object)) { const object = {} as any; use(object[key]); }
for (const key of Object.keys(object)) { use(() => object[key]); }
for (const key of Object.keys(object)) use(key);
for (var key2 of Object.keys(object)) use(object[key2]);
for (const key of Object?.keys(object)) use(object[key]);
for (const key of Object.keys(object) as string[]) use(object[key]);
for (const [key] of Object.keys(object)) use(object[key]);
async function asynchronous() {
	for await (const key of Object.keys(object)) use(object[key]);
}

// Entries
for (const [key, value] of Object.entries(object)) use(key);
for (const [key, value] of Object.entries(object)) use(value, 'é😀', value);
for (const [key, value] of Object.entries(object)) use(key, value);
for (const [key, value] of Object.entries(object)) use();
for (const [key] of Object.entries(object)) use(key);
for (const [, value] of Object.entries(object)) use(value);
for (const[key, value]of Object.entries(object)) use(value);
for (const [key /* a */, value] of Object.entries(object)) use(key);
for (const [key, {a}] of Object.entries(object)) use(key);
for (const [key, value = 1] of Object.entries(object)) use(key);
for (const [key, ...rest] of Object.entries(object)) use(key);
for (const [] of Object.entries(object)) use(key);
for (const entry of Object.entries(object)) use(entry[0]);
for (let [key, value] of Object.entries(object)) { key = 'a'; use(value); }

// Callbacks
Object.keys(object).map(key => object[key]);
Object.keys(object).map(key => [key, object[key]]);
Object.keys(object).map((key) => [key, object[key]]);
Object.keys(object).map((key: string) => object[key]);
Object.keys(object).map(function (key) { return object[key]; });
Object.keys(object).map(function (key) { return [object[key], arguments]; });
Object.keys(object).map(function (key) { return [object[key], function () { return arguments; }]; });
Object.keys(object).map((key, i) => object[key]);
Object.keys(object).map(async key => object[key]);
Object.keys(object).map(key => () => object[key]);
Object.keys(object).map(key => { throw object[key]; });
Object.keys(object).forEach(key => use(object[key]));
Object.entries(object).map(([key]) => key);
Object.entries(object).map(([key, value]) => value);
Object.entries(object).map(([key, value], i) => value + i);
Object.entries(object).map(([key, value], i, all) => value);
Object.entries(object).map(([key, value]: [string, number]) => value);
Object.entries(object).map(([key, value]) => value, use);
Object.entries(object).map?.(([key, value]) => value);
Object.entries(object).filter(([key, value]) => value);
Object.entries(object).reduce((sum, [key, value]) => sum + value, 0);
Object.entries(object).reduce((sum, [key, value]) => sum + value);
Object.entries(object).reduceRight((sum, [key, value], i) => sum + key, '');
Object.entries(object).reduceRight((sum, [key, value], {length}: any) => sum + key, '');
Object.entries(object).every(([key, value]) => class { a = value; });
Object.entries(object).some(([key, value]) => function () { return value; });
Object.entries(object).some(([key, value]) => { return function () { return value; }; });
