declare const array: number[];
declare const matrix: number[][];
declare const typed: Uint8Array;
declare const readonlyArray: readonly string[];
declare const custom: {with(index: number, value: number): void; length: number};
declare const anything: any;
export {};

// Reported.
array.with(-1, 2);
array.with(-1.5, 2);
array.with(-(1), 2);
array.with(-1 as number, 2);
array.with(-Infinity, 2);
array.with(array.length, 2);
array.with((array.length), 2);
array.with(array!.length, 2);
(array as number[]).with(array.length, 2);
matrix[0].with(matrix[0].length, 2);
matrix.with(-1, []).with(-2, []);
typed.with(-1, 2);
readonlyArray.with(-1, '😀ñ');
anything.with(-1);
array
	// comment
	.with(-1, 2);
[1, 2].with(-1, 2);

// Not reported.
array.with(0, 2);
array.with(-0, 2);
array.with(-0.5, 2);
array.with(array.length - 1, 2);
array.with(matrix.length, 2);
array.with(anything, 2);
array.with(...[-1, 2] as const);
array?.with(-1, 2);
array.with?.(-1, 2);
array['with'](-1, 2);
custom.with(-1, 2);
custom.with(custom.length, 2);
