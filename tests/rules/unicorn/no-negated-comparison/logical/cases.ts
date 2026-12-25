declare const a: number;
declare const b: number;
declare const c: number;
declare function read(name: string): number;

export const simple = [!(a === b && b !== c), !(a === b || b !== c), !(a == b && b != c), !(a === b)];
export const skipped = [!(a === b && c), !(a > b && b === c), !(a === b ?? c), !(a === b && !(b === c))];
export const nested = [
	!(a === b && b === c && a === c),
	!(a === b && (b === c || a === c)),
	!((a === b && b === c) || a === c),
	!(a === b && b === c || a === c),
	!((a === b || b === c) && a === c),
	!(a === b && (b === c && a === c)),
	!(a === b || (b === c || a === c)),
	!(a === b || (b === c && a === c)),
	!((a === b) && (b === c)),
	!((((a === b) || b === c)) && ((a === c))),
];
export const comments = [
	!/* keep */(a === b && b === c),
	!(/* keep */ a === b && b === c),
	!(a === b && /* keep */ b === c),
	!(a === b && b === c /* keep */),
];
export const operators = [!(a === b && b === c) === true, typeof !(a === b && b === c), !(a === b && b === c) && a, !(a === b && b === c) || a, !(a === b && b === c) as boolean];
export const multiline = !(
	a === b
	&& b === c
);
export function compact() {
	return!(a === b && b === c);
}
export function newline() {
	return !
		(a === b && b === c);
}
export function thrownNewline() {
	throw !
		(a === b || b === c)
}
export function* generate() {
	yield !
		(a === b || b === c);
	yield !(a === b || b === c);
}
let state = 0
state++
!(a === b && b === c)
state++
!(read("first") === 1 || read("second") === 2)
export { state };
