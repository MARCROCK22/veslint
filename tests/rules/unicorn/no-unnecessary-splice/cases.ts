declare const array: number[];
declare const matrix: number[][];
declare const typed: Uint8Array;
declare const custom: {splice(...values: unknown[]): void};
declare const anything: any;
declare const big: bigint;
declare function use(...values: unknown[]): number;
export {};

// Reported.
array.splice();
use();
array.splice(0, 0);
array.splice(1, -1);
array.splice(use(), 0);
use().toString(); array.splice(2, 0); use();
array.splice(0, 0); // Comment
array.splice(/* comment */ 0, 0);
if (use()) array.splice(0, 0);
if (use()) {
	array.splice(0, 0);
}

matrix[use()].splice(0, 0);
use(array.splice(0, 0));
array.splice(0, 1);
array.splice(0, 1 as number);
(array).splice(0, 1);
(array as number[]).splice(0, 1);
(use() ? array : [1]).splice(0, 1);
const first = array.splice(0, 1);
array.splice(0, 0, 1);
array.splice(0, 0, 1, ...array, (use(), 2));
array.splice(0, -1, use());
array.splice(-1, 1);
array.splice(array.length - 1, 1);
array.splice(array!.length - 1, 1);
matrix[0].splice(matrix[0].length - 1, 1);
array.splice(array.length, 0, 1, 2);
array.splice(array.length, 0, '😀ñ' as any);
array.splice(array.length, 0, use());
array.splice(array.length, 0, (1, 2));
array.splice(0);
array.splice(0, array.length);
(array.splice(0), use());
new (class {
	items = [1];

	clear() {
		this.items.splice(0);
		this.items.splice(0, this.items.length);
		this.items.splice(this.items.length, 0, 1);
		return this.items.splice(0, 1);
	}
})().clear();
anything.splice(0, 1);
new Array(1).splice(0, 1);
[1].splice(0, 1);
array.splice(/* comment */ 0, 1);
use(); [1, 2].splice(0, 0);
array.splice(0, 0)
;[1].splice(1, 0)
for (const value of array) array.splice(0, 0, value);

// Not reported.
array.splice(1, 1);
array.splice(1);
array.splice(-0);
array.splice(-0, 1);
array.splice(0, 2);
array.splice(0, 1, 2);
array.splice(1, 0, 2);
array.splice(big as any, 0);
array.splice(1n as any, 0);
array.splice(0, matrix.length);
array.splice(...[0, 1] as const);
use(array.splice(0));
const all = array.splice(0, array.length);
array?.splice(0, 1);
array.splice?.(0, 1);
matrix?.[0].splice(0, 1);
matrix[matrix?.length].splice(0, 1);
array['splice'](0, 1);
custom.splice(0, 1);
anything[anything?.a].b.splice(0, 1);
(typed as unknown as Set<number> & typeof custom).splice(0, 1);
use(first, all);
