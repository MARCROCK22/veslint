import process from 'node:process';

declare const array: number[];
declare const maybe: number[] | undefined;
declare const mixed: number[] | Set<number>;
declare const anything: any;
declare const unknownValue: unknown;
declare const tuple: [number, number];
declare const readonlyArray: readonly number[];
declare const typed: Uint8Array;
declare const queue: {shift(): number; unshift(value: number): void};
declare const stream: {unshift(chunk: string): void};
declare const other: {stream: {unshift(chunk: string): void}};
class List extends Array<number> {}
class Queue {
	shift() {
		return 1;
	}

	run() {
		this.shift();
	}
}

// Reported.
array.shift();
array.unshift(1);
array?.shift();
maybe?.unshift(1, 2);
maybe!.shift();
(array as number[]).unshift(...array);
[1, 2, 3].shift();
anything.shift();
anything.unshift('ñ😀');
(unknownValue as any[]).shift();
tuple.shift();
mixed.shift();
new List().shift();
array
	// comment
	.shift();
const local = [1];
local.unshift(local.shift()!);

function generic<T extends unknown[]>(values: T, inner: Array<T>) {
	values.shift();
	inner[0].unshift(1);
}

// Not reported.
array.shift?.();
array['shift']();
array.push(1);
array.pop();
queue.shift();
queue.unshift(1);
stream.unshift('a');
process.stdin.unshift('a');
new Queue().shift();
new Set<number>().shift();
'text'.shift();
readonlyArray.shift;
typed.shift();
other.stream.unshift('a');

class Reader {
	stream = anything;

	read() {
		this.unshift('a');
		this.stream.unshift('a');
		this.stream.shift();
	}

	unshift(chunk: string) {
		return chunk;
	}
}

generic([1], [[1]]);
new Reader().read();
new Queue().run();
