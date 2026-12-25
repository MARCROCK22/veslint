// unicorn/no-async-promise-finally

declare const promise: Promise<number>;
declare const thenable: { finally(callback: () => void): void; then(callback: () => void): void };
declare const other: { finally(callback: () => void): void };
declare const maybe: Promise<number> | undefined;
declare const mixed: Promise<number> | { finally(callback: () => void): void };
declare const anything: any;
declare const nothing: unknown;
declare function clean(): Promise<void>;

promise.finally(async () => {});
promise.finally(async function () {});
promise.finally(async function named() {});
promise.finally(async function* () {});
promise.finally(() => {});
promise.finally(function () {});
promise.finally(() => clean());
promise.finally(clean);
promise.finally();
promise.finally(...[async () => {}]);
promise.finally((async () => {}) as any);
promise.finally((async () => {})!);
promise.finally(<any>(async () => {}));
promise.finally((async () => {}) satisfies () => Promise<void>);
promise.finally(((async () => {})));
promise.finally(async () => {}, 1);
promise.then(async () => {}).finally(async () => {});
promise.catch(async () => {});
promise?.finally(async () => {});
maybe?.finally(async () => {});
maybe!.finally(async () => {});
promise.finally?.(async () => {});
promise['finally'](async () => {});
promise[`finally`](async () => {});
const key = 'finally';
promise[key](async () => {});
anything[anything.key](async () => {});
anything.finally(async () => {});
anything.load().finally(async () => {});
(nothing as any).finally(async () => {});
other.finally(async () => {});
thenable.finally(async () => {});
mixed.finally(async () => {});
Promise.all([promise]).finally(async () => {});
new Promise<void>(resolve => resolve()).finally(async () => {});

const arrow = async () => {};
const expression = async function () {};
async function declared() {}
async function* generator() {}
const sync = () => {};
let replaced = async () => {};
const alias = arrow;
promise.finally(arrow);
promise.finally(expression);
promise.finally(declared);
promise.finally(generator);
promise.finally(sync);
promise.finally(replaced);
promise.finally(alias);
promise.finally(arrow as any);
promise.finally(anything ? arrow : sync);

class Queue extends Promise<number> {
	stop() {
		super.finally(async () => {});
		this.finally(async () => {});
	}
}
function generic<T extends Promise<number>, U>(first: T, second: U & Promise<number>) {
	first.finally(async () => {});
	second.finally(async () => {});
}
