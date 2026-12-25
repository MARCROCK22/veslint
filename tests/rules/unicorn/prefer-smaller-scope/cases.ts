import type {Named} from './named';
declare const cond: boolean, list: any[];
declare function compute(value?: any): any;
declare function consume(...values: any[]): void;

// Without initial value: `const` where it is assigned.
function uninitialized() {
	let a;
	if (cond) {
		a = compute();
		consume(a);
	}
	let typed: number;
	if (cond) {
		typed = compute();
		consume(typed);
	}
	let é
	if (cond) {
		(é) = compute();
		consume(é);
	}
	let parens; if (cond) { (parens = (compute())); consume(parens); }
	let sequence; if (cond) { (sequence = (compute(), 1)); consume(sequence); }
	let bare; if (cond) { bare = (compute(), 1); consume(bare) }
	let commented; // why
	if (cond) {
		commented = compute();
		consume(commented);
	}
	let inner /* why */;
	if (cond) {
		inner = compute();
		consume(inner);
	}
	let after;
	if (cond) {
		after = compute(); // why
		consume(after);
	}
	let nested;
	for (const item of list) {
		while (cond) {
			nested = item;
			consume(nested, () => nested);
			if (cond) consume(nested);
		}
	}
	let fn;
	if (cond) {
		const g = () => { fn = 1; consume(fn); };
	}
	let twice;
	if (cond) {
		twice = 1;
		twice = 2;
		consume(twice);
	}
	let unread;
	if (cond) {
		unread = 1;
	}
	let before;
	if (cond) {
		consume(before);
		before = 1;
	}
	let selfRead;
	if (cond) {
		selfRead = compute(selfRead);
		consume(selfRead);
	}
	let outside;
	if (cond) {
		outside = 1;
	}
	consume(outside);
	let compound;
	if (cond) {
		compound += 1;
		consume(compound);
	}
	let expression;
	if (cond) {
		consume(expression = 1, expression);
	}
	let pattern;
	if (cond) {
		[pattern] = list;
		consume(pattern);
	}
	let asserted: any;
	if (cond) {
		(asserted as any) = 1;
		consume(asserted);
	}
	let noBlock;
	if (cond) noBlock = 1, consume(noBlock);
	let one, two;
	if (cond) {
		one = 1;
		consume(one);
	}
	var hoisted;
	if (cond) {
		hoisted = 1;
		consume(hoisted);
	}
	let labelled;
	label: {
		labelled = 1;
		consume(labelled);
	}
	let inTry;
	try {
		inTry = compute();
		consume(inTry);
	} catch {}
	let type;
	if (cond) {
		type = compute();
		const other: typeof type = type;
	}
}

// With a literal: the branch of the `if` right after it.
function initialized() {
	const a = 1;
	if (cond) {
		consume(a);
	}
	let b = 'é'
	if (cond) {
		b += 'x';
		consume(b);
	} else {
		compute();
	}
	const c = `template`;
	if (cond) {
		compute();
	} else {
		consume(c);
	}
	const elseIf = null;
	if (cond) {
		compute();
	} else if (cond) {
		consume(elseIf);
	}
	const regex = /x/;
	if (cond) {
		consume(regex);
	}
	const interpolated = `${cond}`;
	if (cond) {
		consume(interpolated);
	}
	const big = 10n;
	if (cond) {consume(big);}
	const negative = -1;
	if (cond) {
		consume(negative);
	}
	const typed: boolean = true;
	if (cond) {
		consume(typed);
	}
	const asserted = 1 as const;
	if (cond) {
		consume(asserted);
	}
	const inTest = 1;
	if (inTest) {
		consume(inTest);
	}
	const both = 1;
	if (cond) {
		consume(both);
	} else {
		consume(both);
	}
	const apart = 1;
	compute();
	if (cond) {
		consume(apart);
	}
	const closure = 1;
	if (cond) {
		consume(() => closure);
	}
	// A comment.
	const commented = 1;
	if (cond) {
		consume(commented);
	}
	const inside = 1;
	if (cond) {
		// A comment.
		consume(inside);
	}
	const unused = 1;
	if (cond) {
		consume();
	}
	const spaced = 1; if (cond) {   consume(spaced); }
	const statement = 1;
	if (cond) consume(statement);
}
function dynamic() {
	const a = 1;
	if (cond) {
		consume(a);
	}
	let b;
	if (cond) {
		b = 1;
		consume(b);
	}
	return () => eval('a');
}
export function used() {
	switch (cond) {
		case true:
			const a = 1;
			if (cond) {
				consume(a);
			}
	}
}
const top = 1;
if (cond) {
	consume(top);
}
const exported = 1;
if (cond) {
	consume(exported);
}
export {exported};
export const direct = 1;
if (cond) {
	consume(direct);
}
class Block {
	static {
		const a = 1;
		if (cond) {
			consume(a);
		}
		{
			const b = 1;
			if (cond) {
				consume(b);
			}
		}
	}
}

// Type aliases.
type InFunction = {a: number};
function useAlias(): void {
	compute() as InFunction;
	compute() as InFunction;
}
type MultiLine = {
	é: string;
	nested: {
		b: Named;
	};
};
const arrow = () => {
	'use directive';
	return compute() as MultiLine;
};
type SameLine = 1;
function sameLine() { return compute() as SameLine; }
type Empty = 1;
function emptyStart() {return compute() as Empty}
type InSignature = 1;
function inSignature(a: InSignature) {
	return compute() as InSignature;
}
type InTwo = 1;
function first() { return compute() as InTwo; }
function second() { return compute() as InTwo; }
type Unused = 1;
export type Exported = 1;
function useExported() { return compute() as Exported; }
type ExportedLater = 1;
function useExportedLater() { return compute() as ExportedLater; }
export type {ExportedLater};
type Renamed = 1;
function useRenamed() { return compute() as Renamed; }
export {type Renamed as Other};
type Template = `a
b`;
function useTemplate() { return compute() as Template; }
type Query = typeof cond;
function useQuery() { return compute() as Query; }
type Recursive = {next?: Recursive};
function useRecursive() { return compute() as Recursive; }
type Reserved = {default: 1};
function useReserved() { return compute() as Reserved; }
type Dependency = {a: Named};
function useDependency<Named>() { return compute() as Dependency; }
type Generic<T, U extends T = T> = {[K in keyof T]: U};
function useGeneric<T>() { return compute() as Generic<T>; }
type Infer<T> = T extends Array<infer Item> ? Item : never;
function useInfer<Item>() { return compute() as Infer<Item>; }
type Variance<in T> = (a: T) => void;
function useVariance() { return compute() as Variance<1>; }
type Shadowed = 1;
function useShadowed(a: any) { return a as Shadowed; type Other = 1; }
/** Documented. */
type Documented = 1;
function useDocumented() { return compute() as Documented; }
type Trailing = 1; // why
function useTrailing() { return compute() as Trailing; }
type FirstComment = 1;
function useFirstComment() {
	// A comment.
	return compute() as FirstComment;
}
declare type Declared = 1;
function useDeclared() { return compute() as Declared; }
type NoSemicolon = 1
function useNoSemicolon() { return compute() as NoSemicolon; }
type InClass = 1;
class UseInClass {
	a: InClass = 1;
	m() { return compute() as InClass; }
}
type InMethod = 1;
class UseInMethod {
	m() {
		if (cond) {
			return compute() as InMethod;
		}
	}
	n = 1;
}
type InNamespace = 1;
namespace Space {
	type Local = 1;
	function f() { return compute() as InNamespace | Local; }
}
function blocks() {
	type A = 1;
	type B = A;
	{
		type C = B;
		if (cond) {
			compute() as C;
		}
	}
	type D = 1;
	const d = (compute() as D);
	type E = 1;
	for (const a of list) {
		compute() as E; { compute() as E; }
	}
}
type WithValue = 1;
const WithValue = 2;
function useWithValue() { return compute() as WithValue; }
