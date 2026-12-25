declare const numbers: number[];
declare const strings: string[];
declare const bigints: BigInt64Array;
declare const maybe: {values: number[]} | undefined;
declare const anything: any;
export {};

// With the suggestion of `Math.sumPrecise()`.
numbers.reduce((sum, value) => sum + value);
numbers.reduce((sum, value) => value + sum, 0);
numbers.reduceRight((sum, value) => { return sum + value; }, 0);
numbers.reduce(function (sum, value) {
	return sum + value;
});
numbers.reduce((sum, value, index) => sum + value, 0);
(numbers).reduce((sum, value) => sum + value, 0);
(numbers || anything).reduce((sum: number, value: number) => sum + value, 0);
anything.reduce((sum: any, value: any) => sum + value, 0);
const text = '😀' + [1, 2].reduce((ñ, é) => ñ + é);
{
	const values = [1, 2, 3];
	const total = values.reduce((sum, value) => sum + value, 0);
	const start = values.reduce((sum, value) => sum + value);
	const longer = values.reduce(
		(sum, value) => sum + value,
		0,
	);
	console.log(total, start, longer, text);
}

// Without it.
numbers.reduce((sum, value) => sum + value, 1);
numbers.reduce((sum, value) => sum + value, -0);
numbers.reduce((sum, value) => sum + value, 0 as number);
numbers.reduce((sum, value) => sum + sum, 0);
numbers.reduce((sum, value) => sum - value, 0);
numbers.reduce((sum, value) => sum + value + 1, 0);
numbers.reduce((sum, value) => (sum as number) + value, 0);
numbers.reduce((sum, {length}: any) => sum + length, 0);
numbers.reduce((sum, value = 1) => sum + value, 0);
numbers.reduce((sum, value) => /* comment */ sum + value, 0);
numbers.reduce(async (sum, value) => sum + value, 0 as any);
numbers.reduce(sum => sum + 1, 0);
numbers?.reduce((sum, value) => sum + value, 0);
maybe?.values.reduce((sum, value) => sum + value, 0);
strings.reduce((sum, value) => sum + value);
strings.reduce((sum, value) => sum + value, '');
bigints.reduce((sum, value) => sum + value);
anything.reduce((sum: string, value: any) => sum + value, 0);
{
	const values = [1, 2, 3];
	const product = values.reduce((result, value) => result * value, 1);
	const compared = values.reduce((result, value, index) => result > index as any, 1);
	console.log(product, compared);
}
