// unicorn/prefer-then-catch

declare const promise: Promise<number>;
declare const maybe: Promise<number> | undefined;
declare const thenable: PromiseLike<number>;
declare const either: Promise<number> | Promise<string>;
declare const mixed: Promise<number> | PromiseLike<number>;
declare const anything: any;
declare const nothing: unknown;
declare const other: { then(one: unknown, two: unknown): { catch(value: unknown): void } };
declare function onDone(value: unknown): void;
declare function onError(error: unknown): void;
interface MyPromise extends Promise<number> {}
declare const mine: MyPromise;
class SubPromise extends Promise<number> {}
declare const sub: SubPromise;

promise.then(onDone, onError);
promise.then(onDone, error => onError(error));
promise.then(onDone, function (error) { onError(error); });
promise.then(onDone, async error => { onError(error); });
promise.then(value => value, error => { onError(error); });
promise.then(onDone, onError).then(onDone);
promise.then(onDone).then(onDone, onError);
promise.then(onDone, onError,);
promise.then(onDone, (onError));
promise.then(onDone, ((onError)),);
promise.then((onDone), (error => onError(error)));
promise.then(
	onDone,
	onError,
);
promise.then(
	onDone,
	onError
);
promise.then(
	value => onDone(value),
	error => {
		onError(error);
	},
);
promise.then(onDone, onError as any);
promise.then(onDone, <any>onError);
promise.then(onDone, onError!);
promise.then(onDone, (error => onError(error)) as any);
promise.then<number>(onDone as any, onError as any);

// no suggestion
promise.then(onDone, anything.onError);
promise.then(onDone, anything());
promise.then(onDone, anything ? onError : onDone);
promise.then(onDone, anything?.onError);
promise.then(onDone, /* why */ onError);
promise.then(onDone /* why */, onError);
promise.then(onDone, onError /* why */);
promise.then(onDone, onError, /* why */);
promise.then(onDone, onError, // why
);
promise.then(/* why */ onDone, onError);
promise.then(onDone, error => { /* why */ onError(error); });
promise.then(onDone, (/* why */ onError));

// nothing
promise.then(null, onError);
promise.then(undefined, onError);
promise.then(void 0, onError);
promise.then(null as any, onError);
promise.then(undefined!, onError);
promise.then(onDone, null);
promise.then(onDone, undefined);
promise.then(onDone, void 0);
promise.then('null' as any, onError);
promise.then(onDone);
promise.then(onDone, onError, 1);
promise.then(...[onDone, onError]);
promise.then(onDone, ...[onError]);
promise.then?.(onDone, onError);
promise?.then(onDone, onError);
promise['then'](onDone, onError);
promise.catch(onDone, onError);
maybe?.then(onDone, onError);
maybe.then(onDone, onError);
maybe!.then(onDone, onError);
maybe?.finally(() => {}).then(onDone, onError);
(maybe?.finally(() => {})).then(onDone, onError);
{
	const undefined = onDone;
	promise.then(undefined, onError);
}

// types
thenable.then(onDone, onError);
either.then(onDone, onError);
mixed.then(onDone, onError);
anything.then(onDone, onError);
nothing.then(onDone, onError);
other.then(onDone, onError);
mine.then(onDone, onError);
sub.then(onDone, onError);
Promise.resolve(1).then(onDone, onError);
import('./missing').then(onDone, onError);
fetch('').then(onDone, onError);
(async () => {})().then(onDone, onError);
function generic<T extends Promise<number>, U>(one: T, two: U, three: Promise<U>) {
	one.then(onDone, onError);
	two.then(onDone, onError);
	three.then(onDone, onError);
}
async function waiting() {
	await promise.then(onDone, onError);
	return promise.then(onDone, onError);
}
class Derived extends Promise<number> {
	run() {
		super.then(onDone, onError);
		this.then(onDone, onError);
	}
}
