declare const a: number;
declare const b: number;
declare const value: { a?: number };
declare function f(...args: unknown[]): void;

export const plain = [!(a === b), !(a !== b), !(a == b), !(a != b), !(a > b), !(a <= b), !('x' in value), !(value.a === b)];
export const logical = [!(a === b && a !== 1), !(a === b || a !== 1)];
export const doubled = [!!(a === b), !!!(a === b), !(!(a === b))];
export const grouped = [(!(a === b)), !((a === b)), !((a) === (b)), !(((a === b)))];
export const operators = [!(a === b) === true, typeof !(a === b), -!(a === b), !(a === b) as boolean, (!(a === b)) as boolean, (<boolean>!(a === b)), !(a === b)!, !(a === b) satisfies boolean, !(a === b) && b, !(a === b) ? 1 : 2];
export const comments = [
	!/* keep */(a === b),
	! /* keep */ (a === b),
	!(/* keep */ a === b),
	!(a /* keep */ === b),
	!(a === b /* keep */),
	!( // keep
		a === b),
];
f(...!(a === b) as unknown as []);
f(...(!(a === b)) as unknown as []);
export function compact() {
	return!(a === b);
}
export function newline() {
	return !
		(a === b);
}
export function newlineSemicolon() {
	return ! // keep
		(a === b)
}
export function newlineGrouped() {
	return (!
		(a === b));
}
export function newlineMore() {
	return !
		(a === b) && b;
}
export function thrown() {
	throw!(a === b);
}
export function thrownNewline() {
	throw !
		(a === b);
}
export async function wait() {
	await !(a === b);
	return [await !(a === b)];
}
export function* generate() {
	yield !(a === b);
	yield!(a === b);
	yield !
		(a === b);
	yield (!
		(a === b));
	yield* !(a === b) as unknown as number[];
	yield* !
		(a === b) as unknown as number[];
}
let state = 0
state++
!((a) === b)
state++
!([a][0] === b)
state++
!(a === b)
state++
!(`${a}` === `${b}`)
if (a) !(a === b)
!(function () {} === f)
!({}.toString === f)
!(class {} === f)
export const arrow = [() => !({} === f), () => !(a === b)];
export { state };
