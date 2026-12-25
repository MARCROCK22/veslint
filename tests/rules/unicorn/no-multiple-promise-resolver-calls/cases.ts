declare const a: boolean, b: boolean, list: number[];
declare function f(...values: unknown[]): any;

new Promise<void>(resolve => {
	resolve();
	resolve();
});
new Promise<string>((resolve, reject) => {
	if (a) {
		resolve('ñ😀');
	}

	reject(new Error('a'));
});
new Promise<number>((resolve, reject) => {
	if (a) {
		resolve(1);
		return;
	}

	reject(new Error('a'));
});
new Promise<number>((resolve, reject) => {
	if (a) {
		resolve(1);
	} else {
		reject(new Error('a'));
	}
});
new Promise<number>(function (resolve, reject) {
	try {
		resolve(f());
	} catch (error) {
		reject(error);
	}
});
new Promise<number>((resolve, reject) => {
	try {
		resolve(1);
		f();
	} catch (error) {
		reject(error);
	}
});
new Promise<number>((resolve, reject) => {
	try {
		const value = f();
		resolve(value);
	} catch (error) {
		reject(error);
	} finally {
		f();
	}
});
new Promise<number>((resolve, reject) => {
	try {
		f();
	} finally {
		resolve(1);
	}
	reject();
});
new Promise<number>((resolve, reject) => {
	try {
		try {
			f();
		} finally {
			resolve(1);
		}
	} catch {
		reject();
	}
});
new Promise<void>(resolve => {
	for (const item of list) {
		resolve();
	}
});
new Promise<void>(resolve => {
	for (const item of list) {
		if (item) {
			resolve();
			break;
		}
	}
});
new Promise<void>(resolve => {
	while (a) {
		resolve();
		return;
	}
});
new Promise<void>(resolve => {
	while (false) {
		resolve();
	}
	resolve();
});
new Promise<void>(resolve => {
	do {
		resolve();
	} while (false);
});
new Promise<void>(resolve => {
	do {
		resolve();
	} while (a);
});
new Promise<void>(resolve => {
	for (const item of []) {
		resolve();
	}
	for (const key in {}) resolve();
	if (false) resolve();
	if ('') resolve();
	for (; 0; resolve()) resolve();
	resolve();
});
new Promise<void>(resolve => {
	outer: for (const item of list) {
		try {
			resolve();
			continue outer;
		} finally {
			f();
		}
	}
});
new Promise<void>((resolve, reject) => {
	switch (f()) {
		case 1:
			resolve();
		case 2:
			reject();
			break;
		default:
			resolve();
	}
});
new Promise<void>((resolve, reject) => {
	a ? resolve() : reject();
	a && resolve();
	(resolve as () => void)();
	resolve!();
	resolve?.();
});
new Promise<void>((resolve, reject) => {
	resolve();
	process.exit(1);
	reject();
});
new Promise<void>((resolve, reject) => {
	resolve();
	if (a) process.exit(1);
	reject();
});
new Promise<void>((resolve, reject) => {
	if (a) {
		resolve();
		process.exit(0);
	}
	reject();
});
new Promise<void>((resolve, reject) => {
	try {
		process.exit(1);
	} catch {
		resolve();
	}
	reject();
});
new Promise<void>((resolve, reject) => {
	try {
		f();
		process.exit(1);
	} catch {
		resolve();
	}
	reject();
});
new Promise<void>((resolve, reject) => {
	try {
		resolve();
		process.exit(1);
	} catch {
		reject();
	}
	reject();
});
new Promise<void>((resolve, reject) => {
	resolve();
	class Inner {
		static {
			process.exit(1);
		}
		static value = resolve();
		instance = resolve();
	}
	reject();
});
new Promise<void>((resolve, reject) => {
	resolve();
	class Inner {
		static value = process.exit(1);
	}
	reject();
});
new Promise<void>((resolve, reject) => {
	setTimeout(() => {
		resolve();
	}, 1);
	setTimeout(() => {
		resolve();
		reject();
	}, 1);
	resolve();
});
new Promise<void>((resolve, reject) => {
	f().on('a', resolve).on('b', reject);
	f(resolve);
});
new Promise<void>((resolve = f(), reject) => {
	resolve();
	reject();
});
new Promise<void>((resolve, reject, third = resolve()) => {
	resolve();
});
new Promise<void>((resolve, reject, third = process.exit(1)) => {
	resolve();
	resolve();
});
new Promise<void>((resolve, reject) => {
	resolve = f();
	resolve();
	resolve();
	reject();
	reject();
});
new Promise<void>((resolve, reject) => {
	const resolve_ = resolve;
	resolve_();
	resolve();
	{
		const resolve = f();
		resolve();
	}
});
new Promise<number>(async (resolve, reject) => {
	try {
		resolve(await f());
	} catch (error) {
		reject(error);
	}
});
new Promise<number>(async (resolve, reject) => {
	try {
		resolve(1);
		await a;
	} catch (error) {
		reject(error);
	}
});
new Promise<number>(async (resolve, reject) => {
	try {
		resolve(1);
		await import('node:fs');
	} catch (error) {
		reject(error);
	}
	try {
		void import('node:fs');
	} catch (error) {
		reject(error);
	}
});
new Promise<number>((resolve, reject) => {
	try {
		resolve(1);
		throw new Error('a');
	} catch (error) {
		reject(error);
	}
});
new Promise<number>((resolve, reject) => {
	try {
		resolve(1);
		new Date();
	} catch (error) {
		reject(error);
	}
	resolve(f(reject()));
});
new Promise<number>((resolve, reject) => {
	try {
		resolve(1);
		a;
	} catch (error) {
		reject(error);
	}
});
new Promise<void>(((resolve, reject) => {
	resolve();
	reject();
}) as (resolve: () => void, reject: () => void) => void);
new Promise<void>((resolve, reject) => {
	new Promise<void>(inner => {
		inner();
		resolve();
		inner();
	});
	resolve();
});
new Promise<void>((resolve, reject) => {
	if (a) return resolve();
	if (true) {
		resolve();
		return;
	}
	reject();
});
new Promise<void>((resolve, reject) => {
	if (a) {
		if (b) return;
		resolve();
	}
	if (b) reject();
});
new Promise(function * (resolve: any, reject: any) {
	resolve();
	reject();
} as any);
new Promise<void>((...[resolve, reject]) => {
	resolve();
	reject();
});
new (Promise as any)((resolve: any) => { resolve(); resolve(); });
new Promise((resolve: any) => { resolve(); resolve(); }, 1 as never);
Promise((resolve: any) => { resolve(); resolve(); });
function shadowed(Promise: any) {
	new Promise((resolve: any) => { resolve(); resolve(); });
}
new Promise<void>((resolve, reject) => (resolve(), reject()));
new Promise<void>((resolve, reject) => a ? resolve() : (resolve(), reject()));
