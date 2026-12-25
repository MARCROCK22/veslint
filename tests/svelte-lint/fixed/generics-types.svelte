<script lang="ts" generics="T extends boolean, S extends AbortSignal, L extends unknown[], C extends CanvasRenderingContext2D, E extends Error[], M extends Map<string, Date>, I extends HTMLInputElement, H extends URL, K extends { a: number }, N, F extends () => boolean">
	type Address = URL;
	type Check = () => boolean;
	type Context = CanvasRenderingContext2D;
	type Dates = Map<string, Date>;
	type Errors = Error[];
	type Flag = boolean;
	type Input = HTMLInputElement;
	interface Key { a: number }
	type List = unknown[];
	type Signal = AbortSignal;

	export let item: T;
	export let flag: Flag;
	export let nothing: N;
	const check = (): T => item,
	    direct: T = item,
	    isObject: K | undefined = undefined;

	export function addresses (first: H, second: Address): string[] {

	    return [first.toString(), new URL(first).pathname, new URL(second).pathname, second.toString()];

	}
	export function errors (firstErrors: E, secondErrors: Errors): void {

	    if (firstErrors.length > 0) {

	        throw new AggregateError(
firstErrors,'a'
);

	    }
	    if (secondErrors.length > 0) {

	        throw new AggregateError(
secondErrors,'b'
);

	    }

	}
	export function given (value: T, other: Flag, isOther: N, call: F, called: Check): T {

	    return call() && called() && other
	        ? value
	        : item;

	}
	export function inputs (first: I, second: Input): void {

	    first.setAttribute("disabled", 'false');
	    second.setAttribute("disabled", 'false');

	}
	export function keys (object: Record<string, number>, first: K, second: Key): unknown[] {

	    return [{ [first]: 1 }, { [second]: 1 }, object[first], object[second]];

	}
	export function lists (first: L, second: List, third: N & unknown[]): void {

	    for (const [index, element] of first.entries()) {

	        console.log(element, index);

	    }
	    for (const [index, element] of second.entries()) {

	        console.log(element, index);

	    }
	    for (const [index, element] of third.entries()) {

	        console.log(element, index);

	    }
	    console.log([...first, 1], second.concat(1), third.concat(1));

	}
	export function maps (first: M, second: Dates): number {

	    if (first.get("a")) {

	        return 1;

	    }
	    return second.get("a")
	        ? 2
	        : 3;

	}
	export function paths (first: C, second: Context, third: N): void {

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
	export function signals (first: S, second: S, third: Signal, fourth: Signal): AbortSignal[] {

	    const one = new AbortController();
	    first.addEventListener("abort", () => {

	            one.abort();

	        });
	    second.addEventListener("abort", () => {

	            one.abort();

	        });
	    const two = new AbortController();
	    third.addEventListener("abort", () => {

	            two.abort();

	        });
	    fourth.addEventListener("abort", () => {

	            two.abort();

	        });
	    return [one.signal, two.signal];

	}
</script>

<button on:click={() => {

    const local: T = item;
    return local && given(local,
flag,
nothing,
() => true,
() => false);

}}>
	{direct}{isObject}{check()}
</button>
