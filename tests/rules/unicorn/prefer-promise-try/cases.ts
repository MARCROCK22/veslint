// unicorn/prefer-promise-try

declare function load(...values: unknown[]): number;
declare const anything: any;
declare const callback: () => number;

new Promise(resolve => resolve(load()));
new Promise(resolve => { resolve(load()); });
new Promise(resolve => { return resolve(load()); });
new Promise(resolve => resolve(anything.load()));
new Promise(resolve => resolve(anything?.load()));
new Promise(resolve => resolve(anything.load?.()));
new Promise(resolve => resolve(anything?.load().other));
new Promise(resolve => resolve(load()!));
new Promise(resolve => resolve(load() as any));
new Promise(resolve => resolve(<any>load()));
new Promise(resolve => resolve(load() satisfies number));
new Promise(resolve => resolve((load())));
new Promise(resolve => resolve(({ a: load() })));
new Promise(resolve => resolve(({ a: load }).a()));
new Promise(resolve => resolve(function () { return 1; }()));
new Promise(resolve => resolve((() => 1)()));
new Promise(resolve => resolve(load(1, 2)));
new Promise(resolve => resolve(load((1, 2))));
new Promise(resolve => resolve(load(resolve)));
new Promise(resolve => resolve(load(() => resolve(1))));
new Promise(resolve => resolve(load((resolve: any) => resolve(1))));
new Promise(resolve => resolve(eval('1')));
new Promise(resolve => resolve(load(eval('1'))));
new Promise(resolve => resolve(anything.eval('1')));
new Promise(resolve => resolve((0, eval)('1')));
new Promise(resolve => resolve(1));
new Promise(resolve => resolve(load));
new Promise(resolve => resolve(new load()));
new Promise(resolve => resolve(import('a')));
new Promise(resolve => resolve(load(), 1));
new Promise(resolve => resolve(...load()));
new Promise(resolve => resolve?.(load()));
new Promise(resolve => load(load()));
new Promise(resolve => resolve());
new Promise(async resolve => resolve(load()));
new Promise(async resolve => resolve(await load()));
new Promise(function (resolve) { resolve(load()); });
new Promise((resolve, reject) => resolve(load()));
new Promise(() => load());
new Promise(({ resolve }) => resolve(load()));
new Promise((resolve => resolve(load())) as any);
new Promise(resolve => resolve(load()), 1);
new Promise(anything);
Promise(resolve => resolve(load()));
new globalThis.Promise(resolve => resolve(load()));

// types
new Promise<number>(resolve => resolve(load()));
new Promise((resolve: any) => resolve(load()));
new Promise((resolve): void => resolve(load()));
new Promise(<T>(resolve) => resolve(load()));

// comments
new Promise(/* a */ resolve => resolve(load()));
new Promise(resolve => resolve(load(/* a */)));
(/* a */ new Promise(resolve => resolve(load())));
/* a */ new Promise(resolve => resolve(load())); // b

// where it is
(new Promise(resolve => resolve(load())));
((new Promise(resolve => resolve(load()))));
new (new Promise(resolve => resolve(load())))();
new (new Promise(resolve => resolve(load())).foo)();
new (new Promise(resolve => resolve(load()))!.foo.bar)();
new (new Promise(resolve => resolve(load())).foo())();
new (new Promise(resolve => resolve(load())) as any)();
new (anything[new Promise(resolve => resolve(load())) as any])();
new Promise(resolve => resolve(load())).then(callback);
(new Promise(resolve => resolve(load()))).then(callback);
const stored = new Promise(resolve => resolve(load()));
function wrapper() {
	if (anything) return(new Promise(resolve => resolve(load())));
	else if (1) throw(new Promise(resolve => resolve(load())));
	return new Promise(resolve => resolve(load()));
}
async function waiting() {
	await(new Promise(resolve => resolve(load())));
	typeof(new Promise(resolve => resolve(load())));
	for (const a of(new Promise(resolve => resolve(load())) as any)) {}
	(new Promise(resolve => resolve(load())))in anything;
}
function shadowed(Promise: any) {
	new Promise(resolve => resolve(load()));
	Promise.resolve().then(callback);
}

// Promise.resolve().then()
Promise.resolve().then(callback);
Promise.resolve().then(() => load());
Promise.resolve().then(function () { return load(); });
Promise.resolve().then(async () => load());
Promise.resolve().then(anything.load);
Promise.resolve().then(anything?.load);
Promise.resolve().then(callback as any);
Promise.resolve().then(callback!);
Promise.resolve().then(undefined);
Promise.resolve().then(null);
Promise.resolve().then(load());
Promise.resolve().then(callback, callback);
Promise.resolve().then();
Promise.resolve().then(...anything);
Promise.resolve(1).then(callback);
Promise.resolve(undefined).then(callback);
Promise.resolve()?.then(callback);
Promise.resolve().then?.(callback);
Promise.resolve?.().then(callback);
Promise?.resolve().then(callback);
Promise.resolve()['then'](callback);
Promise['resolve']().then(callback);
Promise.reject().then(callback);
Promise.resolve().catch(callback);
Promise.resolve().then(callback).then(callback);
Promise.resolve()!.then(callback);
Promise.resolve<void>().then(callback);
globalThis.Promise.resolve().then(callback);
await Promise.resolve().then(callback);
