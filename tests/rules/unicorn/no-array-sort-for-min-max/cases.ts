declare const numbers: number[];
declare const bigints: bigint[];
declare const bigTyped: BigInt64Array;
declare const typed: Float64Array;
declare const strings: string[];
declare const anything: any;
declare const holder: {values?: number[]};
declare const custom: {sort(compare: (a: number, b: number) => number): number[]};
declare function numbersOf(): number[];
export {};

// Reported.
numbers.sort((a, b) => a - b)[0];
numbers.sort((a, b) => b - a)[0];
numbers.toSorted((a, b) => a - b)[0];
numbers.toSorted((a, b) => a - b).at(0);
numbers.toSorted((a, b) => a - b).at(-1);
numbers.toSorted((a, b) => b - a).at(-1);
numbers.sort(function (a, b) {
	return a - b;
})[0];
numbers.sort((a: number, b: number): number => (a - b))[0];
numbers.sort((a, b) => (a as number) - b!)[0];
[...numbers].sort((a, b) => a - b)[0];
[3, 1, 2].sort((a, b) => a - b)[0];
[3, , 1].sort((a, b) => a! - b!)[0];
numbersOf().sort((a, b) => a - b)[0];
(numbers).sort((a, b) => a - b)[0];
(numbers as number[]).sort((a, b) => a - b)[0];
(anything || numbers).sort((a: number, b: number) => a - b)[0];
anything.sort((a: any, b: any) => b - a).at(0);
typed.sort((a, b) => a - b)[0];
(numbers.sort((a, b) => a - b))[0];
new (numbers.sort((a, b) => a - b)[0] as any)();
new (anything.sort((a: number, b: number) => a - b)[0]).foo();
numbers // comment
	.sort((a, b) => a - b)[0];
numbers.sort((a, b) => /* ñ */ a - b)[0];
const ñandú = numbers.sort((ñ, é) => ñ - é)[0];
const text = '😀' + numbers.sort((a, b) => a - b)[0];
const minimum = holder.values!.sort((a, b) => a - b)[0];

function last(values: number[]) {
	return(values).sort((a, b) => a - b)[0];
}

function* generator(values: number[]) {
	yield[...values].sort((a, b) => a - b)[0];
	return typeof(values).toSorted((a, b) => b - a)[0];
}

class Base extends Array<number> {
	minimum() {
		return super.sort((a, b) => a - b)[0];
	}
}

// Not reported.
numbers.sort((a, b) => a - b)[1];
numbers.sort((a, b) => a - b)[0]++;
numbers.sort((a, b) => a - b)[0] = 1;
[numbers.sort((a, b) => a - b)[0]] = [1];
delete numbers.sort((a, b) => a - b)[0];
for (numbers.sort((a, b) => a - b)[0] of numbers) {
	break;
}

numbers.sort((a, b) => a - b)?.[0];
numbers.sort((a, b) => a - b)?.at(0);
numbers.sort((a, b) => a - b).at(1);
numbers.sort((a, b) => a - b).at();
numbers.sort((a, b) => a - b)['0'];
numbers.sort((a, b) => a - b).length;
numbers.sort()[0];
numbers.sort((a, b) => a + b)[0];
numbers.sort((a, b) => a - a)[0];
numbers.sort((a, b) => a - 1)[0];
numbers.sort((a, b, ...c) => a - b)[0];
numbers.sort(async (a, b) => a - b)[0];
numbers.sort((a, b = 1) => a - b)[0];
numbers?.sort((a, b) => a - b)[0];
holder.values?.sort((a, b) => a - b)[0];
holder?.values.sort((a, b) => a - b)[0];
bigints.sort((a, b) => Number(a - b))[0];
bigints.sort((a, b) => a - b)[0];
bigTyped.sort((a, b) => a - b)[0];
strings.sort((a, b) => a - b)[0];
custom.sort((a, b) => a - b)[0];
['3', '1'].sort((a: any, b: any) => a - b)[0];
[3, '1'].sort((a: any, b: any) => a - b)[0];
[3, undefined].sort((a: any, b: any) => a - b)[0];
const words = ['3', '1'];
words.sort((a: any, b: any) => a - b)[0];

last(numbers);
[...generator(numbers)];
new Base().minimum();
export {ñandú, text, minimum};
