declare const a: boolean, promises: Promise<number>[];
declare function f(...values: unknown[]): number;
declare const settled: PromiseSettledResult<number>[];
declare const settledArray: Array<PromiseSettledResult<string>>;
declare const readonlySettled: readonly PromiseSettledResult<string>[];
declare const fulfilled: PromiseFulfilledResult<number>[];
declare const rejected: PromiseRejectedResult[];
declare const mixed: PromiseSettledResult<number>[] | PromiseFulfilledResult<number>[] | undefined;
declare const tuple: [PromiseSettledResult<number>, PromiseSettledResult<number>];
declare const other: {value: number}[];
declare const anything: any;

const results = await Promise.allSettled(promises);
results.map(result => (result as any).value);
results.map(result => { return (result as any).value; });
results.map(({value}: any) => value);
results.map(({value: ñ}: any) => ñ);
results.map(({value = 1}: any) => value);
results.map(({value: {a}}: any) => a);
results.map(({status, value}: any) => status === 'fulfilled' ? value : undefined);
results.map(({status: state, value}: any) => state !== 'fulfilled' ? undefined : value);
results.map(({status, value}: any) => status === 'rejected' ? value : undefined);
results.map(result => result.status === 'fulfilled' ? result.value : undefined);
results.map(result => result.status === 'fulfilled' && result.value);
results.map(result => result.status === 'rejected' || result.value);
results.map(result => 'rejected' === result.status || result.value);
results.map(result => a && result.status === 'fulfilled' && result.value);
results.map(result => (a || result.status === 'fulfilled') && (result as any).value);
results.map(result => result['status'] === `fulfilled` ? result['value'] : (result as any)[`value`]);
results.map(result => {
	if (result.status === 'rejected') {
		return undefined;
	}

	return result.value;
});
results.map(result => {
	if (result.status !== 'fulfilled') throw new Error('a');
	return result.value;
});
results.map(result => {
	if (result.status !== 'fulfilled') process.exit(1);
	return (result as any).value;
});
results.map(result => {
	if (result.status !== 'fulfilled') {
		f();
	}

	return (result as any).value;
});
results.map(result => {
	if (result.status !== 'fulfilled') {
		if (a) {
			return 1;
		} else {
			throw new Error('a');
		}
	}

	return result.value;
});
results.map(result => {
	if (result.status !== 'fulfilled') {
		return 1;
	}

	f();
	return result.value;
});
results.map(result => {
	if (result.status === 'fulfilled') {
		return result.value;
	} else {
		return (result as any).value;
	}
});
results.map(result => {
	const inner = () => (result as any).value;
	class Inner {
		value = (result as any).value;
	}
	return f(inner, Inner);
});
results.map(function (result) {
	return (result as any).value;
});
results.map(result => {
	const result_ = result;
	return (result_ as any).value;
});
results.map((result, index) => index);
results.map(() => 1);
results.map(f);
results.map(...[f]);
results?.map(result => (result as any).value);
results.map?.(result => (result as any).value);
results['map'](result => (result as any).value);
results.forEach(result => (result as any).value);
results.flatMap(result => (result as any).value);
results.map(result => (result as any)?.value);
results.map(result => (result as any).a.value);
results.map((result: PromiseFulfilledResult<number>) => result.value);
results.map((result, index) => (result as any).value, 1);

results.filter(result => result.status === 'fulfilled').map(result => result.value);
results.filter(({status}) => status === 'fulfilled').map(result => (result as any).value);
results.filter(result => result.status === 'rejected').map(result => (result as any).value);
results.filter(result => { return a && result.status === 'fulfilled'; }).map(result => (result as any).value);
results.filter(result => a).filter(result => result.status === 'fulfilled').filter(Boolean).map(result => (result as any).value);
results.filter(Boolean).map(result => (result as any).value);
(results.filter(result => a) as PromiseFulfilledResult<number>[]).map(result => result.value);
(<PromiseFulfilledResult<number>[]>results).map(result => result.value);
(anything as PromiseSettledResult<number>[]).map(result => (result as any).value);
(anything as Array<PromiseRejectedResult | PromiseFulfilledResult<number>>).map(result => (result as any).value);

(await Promise.allSettled(promises)).map(result => (result as any).value);
(await Promise['allSettled'](promises)).map(result => (result as any).value);
(await Promise.allSettled(promises))!.map(result => (result as any).value);
(await Promise.all(promises)).map(result => (result as any).value);

settled.map(result => (result as any).value);
settledArray.map(result => (result as any).value);
readonlySettled.map(result => (result as any).value);
fulfilled.map(result => result.value);
rejected.map(result => (result as any).value);
mixed!.map((result: any) => result.value);
tuple.map(result => (result as any).value);
other.map(result => result.value);
anything.map((result: any) => result.value);

const filtered = results.filter(result => result.status === 'fulfilled');
filtered.map(result => (result as any).value);
const again = results;
again.map(result => (result as any).value);
let changing = await Promise.allSettled(promises);
changing.map(result => (result as any).value);
const typed: PromiseSettledResult<number>[] = anything;
typed.map(result => (result as any).value);
const typedFulfilled: PromiseFulfilledResult<number>[] = anything;
typedFulfilled.map(result => result.value);

Promise.allSettled(promises).then(results => results.map(result => (result as any).value));
Promise.allSettled(promises).then(results => {
	f('ñ😀');
	return results.filter(Boolean).map(result => (result as any).value);
});
Promise.allSettled(promises).then(results => results.filter(result => result.status === 'fulfilled').map(result => result.value));
Promise.allSettled(promises).then(results => results.map(result => result.status === 'fulfilled' ? result.value : 1));
Promise.allSettled(promises).then(function (results: any) {
	return f(results.map((result: any) => result.value), results.map((result: any) => result.value));
});
Promise.allSettled(promises).then(([first]) => (first as any).value);
Promise.allSettled(promises).then(results => () => results.map(result => (result as any).value));
Promise.allSettled(promises).then(results => f(results), results => results.map((result: any) => result.value));
Promise.all(promises).then(results => results.map(result => (result as any).value));

function generic<T>(values: PromiseSettledResult<T>[], more?: PromiseSettledResult<T>[]) {
	values.map(result => (result as any).value);
	more?.map(result => (result as any).value);
	more!.map(result => (result as any).value);
}
export {};
