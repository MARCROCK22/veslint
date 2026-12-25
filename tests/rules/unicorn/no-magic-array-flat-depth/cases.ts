declare const array: number[][][];
declare const maybe: number[][] | undefined;
declare const depth: 2;
declare const custom: {flat(depth: number): void};
declare const anything: any;
export {};

// Reported.
array.flat(2);
array.flat(0);
array.flat(-1);
array.flat(+3);
array.flat(2 as number);
array.flat((2));
array.flat(0x2);
array.flat(1.5);
array.flat(2,);
array.flat<number[][][], 2>(2);
maybe?.flat(2);
anything.flat(99).flat(98);
(array as any[]).flat(20);
[[1]].flat(2);
array /* 😀 */ . /* ñ */ flat(2);
array.flat(2 /* eslint-disable-line no-magic-numbers */);
array.flat(
	// eslint-disable-next-line no-magic-numbers
	2,
);

// Not reported.
array.flat();
array.flat(1);
array.flat(1.0);
array.flat(+1);
array.flat(depth);
array.flat(Infinity);
array.flat(Number.POSITIVE_INFINITY);
array.flat(/* explanation */ 2);
array.flat(2 /* explanation */);
array.flat(
	2, // Because
);
array.flat(...[2]);
array.flat?.(2);
array['flat'](2);
custom.flat(2);
array.flat(2n as any);
array.flat('2' as any);
