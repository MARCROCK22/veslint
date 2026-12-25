// unicorn/prefer-promise-static-methods

declare const value: number;
declare const existing: Promise<number>;
declare const anything: any;
const known = 1;
const text = 'a';
let changing = 1;

new Promise(resolve => resolve());
new Promise(resolve => resolve(1));
new Promise(resolve => resolve('a'));
new Promise(resolve => resolve(null));
new Promise(resolve => resolve(/a/));
new Promise(resolve => resolve(`a`));
new Promise(resolve => resolve(`a${value}`));
new Promise(resolve => resolve(undefined));
new Promise(resolve => resolve(value));
new Promise(resolve => resolve(known));
new Promise(resolve => resolve(text));
new Promise(resolve => resolve(changing));
new Promise(resolve => resolve(existing));
new Promise(resolve => resolve(anything.a));
new Promise(resolve => resolve(-1));
new Promise(resolve => resolve(1, 2));
new Promise(resolve => resolve(...anything));
new Promise(resolve => { resolve(1); });
new Promise(resolve => { return resolve(1); });
new Promise(resolve => { resolve(1); resolve(2); });
new Promise(function (resolve) { resolve(1); });
new Promise(function (resolve) { return resolve(1); });
new Promise(function named(resolve) { resolve(named); });
new Promise(function named(resolve) { resolve(1); });
new Promise(function (resolve) { resolve(arguments); });
new Promise(resolve => resolve(arguments));
new Promise(resolve => resolve(resolve));
new Promise((resolve, reject) => resolve(reject));
new Promise((resolve, reject) => reject(resolve));
new Promise((resolve, reject) => resolve(1));
new Promise((resolve, reject) => reject(1));
new Promise((resolve, reject) => reject());
new Promise((resolve, reject) => reject(value));
new Promise((resolve, reject) => reject(existing));
new Promise((resolve, reject) => { reject(value); });
new Promise((_, reject) => reject(value));
new Promise((a, a) => a(1));
new Promise((resolve, reject, extra) => resolve(1));
new Promise(() => value);
new Promise(({ resolve }) => resolve(1));
new Promise((...resolve) => resolve(1));
new Promise((resolve = anything) => resolve(1));
new Promise(async resolve => resolve(1));
new Promise(function* (resolve) { resolve(1); });
new Promise(function (this: any, resolve) { resolve(1); });
new Promise(function (this: any) { this(1); });
new Promise(resolve => resolve?.(1));
new Promise(resolve => (resolve(1)));
new Promise(resolve => void resolve(1));
new Promise(resolve => other(1));
new Promise(resolve => resolve.call(1));
new Promise(resolve => new resolve(1));
new Promise(resolve => resolve!(1));
new Promise((resolve => resolve(1)));
new Promise((resolve => resolve(1)) as any);
new Promise(anything);
new Promise();
new Promise(resolve => resolve(1), 1);
Promise(resolve => resolve(1));

// types
new Promise<number>(resolve => resolve(1));
new Promise<number>((_, reject) => reject(1));
new Promise<Map<string, number>>((_, reject) => reject(1));
new Promise<void>(resolve => resolve());
new Promise((resolve: any) => resolve(1));
new Promise((resolve, reject: any) => resolve(1));
new Promise((resolve): void => resolve(1));
new Promise(<T>(resolve) => resolve(1));
new Promise(resolve => resolve<number>(1));

// comments
new Promise(/* a */ resolve => resolve(1));
new Promise(resolve => resolve(/* a */ 1));
new Promise(resolve => resolve(1)) /* a */;
new Promise(resolve => {
	// a
	resolve(1);
});

// where it is
new (new Promise(resolve => resolve(1)))();
new (new Promise(resolve => resolve(1)).foo)();
new (new Promise(resolve => resolve(1)).foo.bar)(1);
new new Promise(resolve => resolve(1))();
new new Promise(resolve => resolve(1)).constructor(anything);
new (new Promise((_, reject) => reject(1))!)();
new Promise(resolve => resolve(1)).then(anything);
(new Promise(resolve => resolve(1)));
const stored = new Promise(resolve => resolve(1));
export default new Promise(resolve => resolve(1));
function wrapper() {
	return new Promise(resolve => resolve(1));
}
async function waiting() {
	await new Promise(resolve => resolve(1));
	await new Promise(resolve => resolve(NaN));
	await new Promise(resolve => resolve(Infinity));
}
function shadowed(Promise: any) {
	return new Promise(resolve => resolve(1));
}
new globalThis.Promise(resolve => resolve(1));
if (anything) {
	const known = anything;
	new Promise(resolve => resolve(known));
}
