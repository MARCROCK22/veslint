<script lang="ts" generics="T extends boolean, S extends AbortSignal, L extends unknown[], C extends CanvasRenderingContext2D, E extends Error[], M extends Map<string, Date>, I extends HTMLInputElement, H extends URL, K extends { a: number }, N, F extends () => boolean">
	type Flag = boolean;
	type Signal = AbortSignal;
	type List = unknown[];
	type Context = CanvasRenderingContext2D;
	type Errors = Error[];
	type Dates = Map<string, Date>;
	type Input = HTMLInputElement;
	type Address = URL;
	type Key = { a: number };
	type Check = () => boolean;

	export let item: T;
	export let flag: Flag;
	export let nothing: N;
	const direct: T = item;
	const isObject: K | undefined = undefined;
	const check = (): T => item;

	export function given(value: T, other: Flag, isOther: N, call: F, called: Check): T {
		return call() && called() && other ? value : item;
	}
	export function signals(first: S, second: S, third: Signal, fourth: Signal): AbortSignal[] {
		const one = new AbortController();
		first.addEventListener('abort', () => one.abort());
		second.addEventListener('abort', () => one.abort());
		const two = new AbortController();
		third.addEventListener('abort', () => two.abort());
		fourth.addEventListener('abort', () => two.abort());
		return [one.signal, two.signal];
	}
	export function lists(first: L, second: List, third: N & unknown[]): void {
		for (let index = 0; index < first.length; index++) {
			console.log(first[index], index);
		}
		for (let index = 0; index < second.length; index++) {
			console.log(second[index], index);
		}
		for (let index = 0; index < third.length; index++) {
			console.log(third[index], index);
		}
		console.log(first.concat(1), second.concat(1), third.concat(1));
	}
	export function paths(first: C, second: Context, third: N): void {
		for (const y of [1, 2]) {
			first.moveTo(0, y);
			first.lineTo(1, y);
			first.stroke();
			second.moveTo(0, y);
			second.lineTo(1, y);
			second.stroke();
		}
		console.log(third);
	}
	export function errors(firstErrors: E, secondErrors: Errors): void {
		if (firstErrors.length > 0) {
			throw new Error('a');
		}
		if (secondErrors.length > 0) {
			throw new Error('b');
		}
	}
	export function maps(first: M, second: Dates): number {
		if (first.get('a')) {
			return 1;
		}
		return second.get('a') ? 2 : 3;
	}
	export function inputs(first: I, second: Input): void {
		first.setAttribute('disabled', 'false');
		second.setAttribute('disabled', 'false');
	}
	export function addresses(first: H, second: Address): string[] {
		return [first.toString(), second.toString(), new URL(first).pathname, new URL(second).pathname];
	}
	export function keys(object: Record<string, number>, first: K, second: Key): unknown[] {
		return [object[first], object[second], { [first]: 1 }, { [second]: 1 }];
	}
</script>

<button on:click={() => { const local: T = item; return local && given(local, flag, nothing, () => true, () => false); }}>
	{direct}{isObject}{check()}
</button>
