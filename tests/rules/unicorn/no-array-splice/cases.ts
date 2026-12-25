declare const items: number[];
declare const numbers: number[];
declare const flag: boolean;
declare function use(...values: unknown[]): number;
export {};

// Reported, with the suggestion.
export function reported() {
	let literal = [1, 2, 3];
	literal.splice(1, 1);
	let typed: number[] = [1, 2, 3];
	typed.splice(1, 2, 4, 5);
	let generic: Array<number> = new Array(3);
	generic.splice(1, 1);
	let created = Array(3);
	created.splice(use(), 1);
	let from = Array.from(items);
	from.splice(1);
	let of = Array.of(1, 2);
	of.splice(1, 1);
	let mapped = items.map(value => value * 2);
	mapped.splice(1, 1);
	let filtered = items.filter(Boolean) as number[];
	filtered.splice(1, 1);
	var sorted = items.toSorted();
	sorted.splice(1, 1);
	let asserted = [1, 2, 3];
	(asserted as number[]).splice(1, 1);
	asserted!.splice(2, 1);
	let used = [3, 1, 2];
	used.push(4);
	used['reverse']();
	used.sort();
	used[0];
	use(used.length, used[1], used['2'], used?.length, ...used, used[1 as number]);
	used.splice(1, 1);
	let ñandú = ['é', '😀'];
	ñandú./* comment */splice(1, 1, '😀');
	use(...ñandú);
	let sequence = [1, 2, 3];
	(sequence.splice(1, 1), use());
	if (flag) sequence.splice(2, 1);
}

// Not reported.
let topLevel = [1, 2, 3];
topLevel.splice(1, 1);
export let exported = [1];
exported.splice(1, 1);

export function kept(parameter: number[], tuple: [number, number]) {
	const constant = [1, 2, 3];
	constant.splice(1, 1);
	parameter.splice(1, 1);
	numbers.splice(1, 1);
	let readonlyArray: readonly number[] = [1, 2, 3];
	(readonlyArray as number[]).splice(1, 1);
	let tupleArray: [number, number] = [1, 2];
	tupleArray.splice(1, 1);
	let assertedTuple = [1, 2] as [number, number];
	assertedTuple.splice(1, 1);
	let copied = tuple;
	copied.splice(1, 1);
	let removed = [1, 2, 3];
	const value = removed.splice(1, 1);
	let escaped = [1, 2, 3];
	use(escaped);
	escaped.splice(1, 1);
	let reassigned = [1, 2, 3];
	reassigned.splice(1, 1);
	reassigned = items;
	let aliased = [1, 2, 3];
	aliased.splice(1, 1);
	const alias = aliased;
	let captured = [1, 2, 3];
	captured.splice(1, 1);
	captured.forEach(value => use(value));
	let sortedWith = [1, 2, 3];
	sortedWith.splice(1, 1);
	sortedWith.sort((a, b) => a - b);
	let effect = [1, 2, 3];
	effect.splice(1, 1);
	effect.push(use());
	let usedPush = [1, 2, 3];
	usedPush.splice(1, 1);
	use(usedPush.push(1));
	let written = [1, 2, 3];
	written.splice(1, 1);
	written[0] = 1;
	written.length = 0;
	let labelled = [1, 2, 3];
	labelled.splice(1, 1);
	use(labelled['01'], labelled[-1]);
	let typeUsed = [1, 2, 3];
	typeUsed.splice(1, 1);
	type Used = typeof typeUsed;
	let withoutInitializer: number[];
	withoutInitializer = [];
	withoutInitializer.splice(1, 1);
	let {length: destructured, ...rest} = [1];
	let optional = [1, 2, 3];
	optional?.splice(1, 1);
	let computed = [1, 2, 3];
	computed['splice'](1, 1);
	let sliced = items.slice();
	sliced.splice(1, 1);
	let shifts = [1, 2, 3];
	shifts.splice(0, 1);
	let noOperation = [1, 2, 3];
	noOperation.splice(1, 0);
	let last = [1, 2, 3];
	last.splice(-1, 1);
	let set = new Set() as unknown as {splice(start: number, count: number): void};
	set.splice(1, 1);
	for (let element of [[1]]) {
		element.splice(1, 1);
	}

	return [value, alias, rest, destructured] as unknown as Used;
}

export function generics<T extends unknown[]>(value: T) {
	let array = [1, 2, 3] as unknown as T;
	array.splice(1, 1);
	let mapped: unknown[] = value.map(String);
	mapped.splice(1, 1);
}

var redeclared = [1, 2, 3];
var redeclared = items;
redeclared.splice(1, 1);
