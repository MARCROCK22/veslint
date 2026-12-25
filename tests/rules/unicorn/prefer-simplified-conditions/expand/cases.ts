declare const a: boolean;
declare const b: boolean;
declare const min: number;
declare const max: number;
declare const text: string;
declare const object: Record<string, boolean>;
let index = 0;
export const values = [!(a && b), !(a || b), !(min <= index && index <= max), !(!a && b), !(text && a), !(!text && a), !(a ?? b), !(a === b && text), !((a, b) && text), !(a && (b || text)), !(a && b && text)];
export const starts = [() => !({}.toString === text as never && a), () => !(!{}.toString && a)];
export const operators = [!(a && b) && a, !(a && b) || a, !(a || b) || a, a && !(a && b), !(a && b) === a, !(a && b) as boolean, `${!(a && b)}`, (!(a && b)).toString(), !!(a && b), !!!(a && b)];
if (!(a && b)) index++;
if (!(!text && b)) index++;
if (!('a' in object && b)) index++;
if (!(function () {} === null && b)) index++;
export async function wait() {
	return [await !(a && b)];
}
export function compact() {
	return!(a && b);
}
export function newline() {
	return !
		(a && b);
}
index++
!(a && b)
index++
!((a) === b && b)
index++
!([a][0] === b && b)
index++
!(!(a) && b)
export { index };
