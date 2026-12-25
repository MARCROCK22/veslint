declare const array: number[];
declare const strings: string[];
declare const reducer: (accumulator: number, element: number) => number;
declare const set: Set<number>;
declare const anything: any;
declare const maybe: number[] | undefined;
declare const typed: Int8Array;
declare const collection: {reduce(callback: (a: number, b: number) => number): number};
declare function use(...values: unknown[]): number;
export {};

// Reported.
array.reduce((accumulator, element) => use(accumulator, element));
array.reduceRight((accumulator, element) => use(accumulator, element), 0);
array?.reduce((accumulator, element) => use(accumulator, element), 0);
maybe?.reduceRight(reducer);
array.reduce(reducer, 0);
array.reduce(use as any, 0);
anything.reduce(reducer);
typed.reduce((accumulator, element) => {
	accumulator += element;
	return accumulator;
}, 0);
array.reduce(function (accumulator, element) {
	return use(accumulator, element);
}, 0);
[].reduce.call(array, reducer);
[].reduceRight.call(array, reducer as any, 0);
[].reduce.call(array);
[].reduce.call(...anything);
[].reduce.apply(array, [reducer] as any);
Array.prototype.reduce.call(array, reducer as any);
Array.prototype.reduceRight.apply(array, anything);
array
	// comment
	.reduce((a, b) => { return; }, 0 as any);

// Fixed: a loop.
{
	const values = [1, 2, 3];
	const total = values.reduce((sum, value) => use(sum, value), 0);
	const product = values.reduce((sum, value) => sum && value);
	const object = values.reduce((result, value) => ({...result, [value]: value}), {});
	const indexed = values.reduce((result, value, position) => use(result, value, position), 0)
	const whole = values.reduce((result, value, position, all) => use(result) || (all, position), 0);
	const array2 = values.reduce((result, value, position, all) => position || all as any, 0);
	const block = values.reduce(function (result, value) {
		return use(result, value);
	}, (0));
	const emoji = values.reduce((ñ, é) => ñ + use('😀', é, 'ñ') || é, use.length);
	if (total) {
		const nested = values.reduce((a, b) => use(a, b));
		use(nested);
	}

	use(total, product, object, indexed, whole, array2, block, emoji);
}

{
	const values = [1, 2, 3];
	const element = 1;
	const index = 2;
	const isFirst = true;
	const named = (accumulator: number, item: number) => use(accumulator, item);
	const plain = (accumulator, item) => use(accumulator, item);
	const withArray = (accumulator, item, position, all) => all || accumulator;
	const one = values.reduce(plain, 0);
	const two = values.reduce(plain);
	const three = values.reduce(named, 0);
	const four = values.reduce(withArray, 0);
	const five = values.reduce(reducer, 0);
	const six = values.reduce(later, 0);
	const later = (accumulator, item) => use(accumulator, item);
	use(element, index, isFirst, one, two, three, four, five, six);
}

// Reported without a fix.
{
	const values = [1, 2, 3];
	let changing = [1];
	const empty = [];
	const holes = [, ,];
	const a1 = values.reduce((sum, value) => use(sum, value), use());
	const a2: number = values.reduce((sum, value) => use(sum, value), 0);
	const a3 = values.reduce<number>((sum, value) => use(sum, value), 0);
	const a4 = values.reduce((sum: number, value) => use(sum, value), 0);
	const a5 = values.reduce((sum, value): number => use(sum, value), 0);
	const a6 = values.reduce((sum, value) => use(sum, value), 0), a7 = 1;
	let a8 = values.reduce((sum, value) => use(sum, value), 0);
	const a9 = changing.reduce((sum, value) => use(sum, value), 0);
	const b1 = empty.reduce((sum, value) => use(sum, value));
	const b2 = holes.reduce((sum, value) => use(sum, value));
	const b3 = empty.reduce((sum, value) => use(sum, value), 0);
	const b4 = values.reduce((sum, value) => use(sum, value) /* comment */, 0);
	const b5 = values.reduce((sum, value) => use(sum, value), 0); // Comment
	const b6 = values.reduce((sum, value) => (use(sum), value), 0);
	const b7 = values.reduce((sum, value) => use(sum.toFixed(), value), 0);
	const b8 = values.reduce((sum, value) => use(() => sum, value), 0);
	const b9 = values.reduce((sum, value) => (sum = value), 0);
	const c1 = values.reduce((sum, value) => ({sum}) as any, 0);
	const c2 = values.reduce((sum, value) => use(values, sum), 0);
	const c3 = values.reduce((sum, value) => use(this, sum), 0);
	const c4 = values.reduce(function (sum, value) {
		return use(arguments, sum);
	}, 0);
	const c5 = values.reduce((sum, value) => ({method() {}}) as any, 0);
	const c6 = values.reduce((sum, value) => eval('sum') || sum, 0);
	const c7 = values.reduce((sum, [value]: any) => use(sum, value), 0);
	const c8 = values.reduce((sum, value) => class {} as any, 0);
	const c9 = values.reduce(function self(sum, value) {
		return use(self, sum);
	}, 0);
	const d1 = values.reduce((sum, value, index, all) => use(all, sum), 0);
	const d2 = values.reduce((sum, value) => use(sum, value), values as any);
	const d3 = values.reduce((sum, value) => value || sum, values as any);
	const d4 = values.reduce(async (sum, value) => use(sum, value), 0 as any);
	const d5 = array.reduce((sum, value) => use(sum, value), 0);
	const d6 = values.reduceRight((sum, value) => use(sum, value), 0);
	const d7 = (values.reduce((sum, value) => use(sum, value), 0));
	const d8 = (values).reduce((sum, value) => use(sum, value), 0);
	const d9 = values.reduce((sum, value) => { return new.target || sum; }, 0);
	use(a1, a2, a3, a4, a5, a6, a7, a8, a9, b1, b2, b3, b4, b5, b6, b7, b8, b9, c1, c2, c3, c4, c5, c6, c7, c8, c9, d1);
	use(d2, d3, d4, d5, d6, d7, d8, d9);
}

switch (use()) {
	case 1:
		const inCase = [1].reduce((sum, value) => use(sum, value), 0);
}

export const exported = array.reduce((sum, value) => use(sum, value), 0);

// Not reported.
array.reduce((sum, value) => sum + value, 0);
array.reduce((sum, value) => sum * value);
array.reduceRight((sum, value) => { return sum - value; });
strings.reduce(function (sum, value) {
	return sum + value;
});
array.reduce();
array.reduce(1 as any, 2, 3);
array.reduce(null, 0);
array.reduce('text' as any);
array.reduce?.(reducer);
array['reduce'](reducer);
set.reduce(reducer);
collection.reduce(reducer);
[].reduce.call(array, 'text' as any);
Array.reduce.call(array, reducer);
[1].reduce.call(array, reducer);
