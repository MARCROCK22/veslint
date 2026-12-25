declare const array: number[];
declare const maybe: number[] | undefined;
declare const router: {push(path: string): Promise<void>};
declare const stream: number[];
declare const custom: {push(value: number): string};
declare const set: Set<number> & {push(value: number): number};
declare const anything: any;
declare function use(...values: unknown[]): number;

// Reported.
const length = array.push(1);
use(array.unshift(1));
const callback = () => array.push(1);
array.forEach(value => array.push(value));
const optional = maybe?.push(1);
const optionalCall = array.push?.(1);
let assigned = (array as number[]).push(1);
assigned = stream.push(1);
const awaited = anything.items.push(1);
use(array.push(1) ? 1 : array.unshift(2));
const text = `${array.push(1)} 😀ñ ${array.push(2)}`;
export default array.push(1);

export function one() {
	return array.push(1);
}

export function two() {
	return array.push(1)
}

export function three() {
	use()
	return [1].push(2);
}

export function four() {
	if (use()) return array.push(1);
	return ((array)).push(1);
}

export function five() {
	return (array.push(1));
}

export function six() {
	return /* comment */ array.push(1);
}

export function seven() {
	return array.push(/* comment */ 1);
}

export function eight() {
	return function () {
		return 1 as any;
	}().push(1);
}

export function nine() {
	return array.push(1) as number;
}

export function ten() {
	const a = 1
	return (use() ? array : [1]).push(1); // comment
}

export function eleven() {
	return array.push(1) || array.unshift(1);
}

switch (use()) {
	case 1:
		(() => { return array.unshift(1, 2) })();
}

// Not reported.
array.push(1);
array.push(1), use();
void array.push(1);
use() && array.push(1);
use() ? array.push(1) : array.unshift(1);
for (array.push(1); use(); array.push(1)) {}
(array.push(1) as number);
array.push();
array['push'](1);
const routed = router.push('/');
const chained = anything.push(1).catch(() => {});
const string = array.push(1).toString();
const setPushed = set.push(1);
use(anything.router.push('/'));

class Component {
	router = router;
	$router = router;
	items = [1];

	go() {
		const own = this.push(1);
		const self = this.router.push('/');
		const dollar = this.$router.push('/');
		return this.items.push(1);
	}

	push(value: number) {
		return value;
	}
}

export {length, callback, optional, optionalCall, assigned, awaited, text, routed, chained, string, setPushed, Component, custom};
