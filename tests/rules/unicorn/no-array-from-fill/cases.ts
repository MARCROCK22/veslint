declare const size: number;
export {};

// Reported.
Array.from({length: 3}).fill(0);
Array.from({length: size}).fill();
Array.from({'length': size}).fill(undefined);
Array.from<number>({length: 3}).fill(0);
(Array.from({length: 3})).fill(0);
Array
	.from({length: 3}) // comment
	.fill('é😀');
Array.from({length: 3}).fill(0).map((_, index) => index);
Array.from({length: Array.from({length: 2}).fill(1).length}).fill(0);
Array.from({length: 3}).fill(...[0]);

// Not reported.
Array.from({length: 3}, () => 0);
Array.from({length: 3}).fill(0, 1);
Array.from({length: 3})?.fill(0);
Array.from({length: 3}).fill?.(0);
Array?.from({length: 3}).fill(0);
Array.from?.({length: 3}).fill(0);
Array.from({length: 3})['fill'](0);
Array.from({['length']: 3}).fill(0);
Array.from({length: 3, 0: 1}).fill(0);
Array.from({length() {
	return 3;
}} as unknown as ArrayLike<number>).fill(0);
Array.from({get length() {
	return 3;
}}).fill(0);
Array.from({...{length: 3}}).fill(0);
Array.from({length: 3} as ArrayLike<number>).fill(0);
(Array.from({length: 3}) as number[]).fill(0);
Array.from([1, 2]).fill(0);
Array.from({size} as unknown as ArrayLike<number>).fill(0);
new Array(3).fill(0);
globalThis.Array.from({length: 3}).fill(0);

const length = 3;
Array.from({length}).fill(0);

function shadowed(Array: ArrayConstructor) {
	return Array.from({length: 3}).fill(0);
}

shadowed(Array);
