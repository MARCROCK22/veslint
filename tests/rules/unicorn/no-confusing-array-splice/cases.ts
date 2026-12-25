declare const array: number[];
declare const matrix: number[][];
declare const index: number;
declare const custom: {splice(a: number, b: number, c: number): void};
declare const anything: any;
declare function use(...values: unknown[]): number;
export {};

// Reported: one element is replaced.
array.splice(1, 1, 2);
array.splice(index, 1, 2);
array.splice(index as number, 1, 2);
array.splice((use(), index), 1, (use(), 2));
array.splice(use(), 1, 2);
array.splice(array.length, 1, 2);
(array).splice(1, 1, 2);
array.splice(1, 1.5, 2);
array.splice('1' as any, 1, 2);
array.splice('01' as any, 1, 2);
array.splice(true as any, 1, 2);
array.splice(NaN, 1, 2);
array.splice(undefined!, 1, 2);
array.splice(1.5, 1, 2);
array.splice(-1, 1, 2);
array.splice(1, 1, '😀ñ' as any);
array.splice(/* comment */ 1, 1, 2);
array.splice(1 /* comment */, 1, 2);
matrix[0].splice(1, 1, 2);
(array as number[]).splice(1, 1, 2);
const removed = array.splice(1, 1, 2);
const copy = array.toSpliced(1, 1, 2);
const negative = array.toSpliced(-1, 1, 2);
const length = array.toSpliced(array.length, 1, 2);
const sequence = array.toSpliced((use(), 1), 1, (use(), 2));
const comments = array.toSpliced(1, /* comment */ 1, 2);
const chained = matrix[0].toSpliced(index, 1, 2).toSpliced(index, 1, 3);
const conditional = (index ? array : [1]).toSpliced(index, 1, 2);
use(removed, copy, negative, length, sequence, comments, chained, conditional);
function keyword() {
	return(array).toSpliced(1, 1, 2);
}

function* generator() {
	yield[1].toSpliced(1, 1, 2);
}

class Items {
	items = [1];

	replace(element: number) {
		this.items.splice(index, 1, element);
		this.items.splice(-1, 0, element);
		return this.items.toSpliced(-1, 0, element);
	}
}

// Reported: an insertion at -1.
array.splice(-1, 0, 2);
array.splice(-1.5, 0, 2);
array.splice(-1, -2, 2);
array.splice(-1, 0, use());
array.splice(/* comment */ -1, 0, 2);
array.splice(-/* comment */1, 0, 2);
matrix[0].splice(-1, 0, 2);
anything.a.b.splice(-1, 0, 2);
use(array.toSpliced(-1, 0, 2));

// Not reported.
array.splice(1, 2, 3);
array.splice(1, 1);
array.splice(1, 1, 2, 3);
array.splice(1, 0, 2);
array.splice(-2, 0, 2);
array.splice(1, index, 2);
array.splice(...[1, 1] as const, 2);
array?.splice(1, 1, 2);
array.splice?.(1, 1, 2);
array['splice'](1, 1, 2);
custom.splice(1, 1, 2);
keyword();
generator();
new Items().replace(1);
