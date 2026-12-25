declare const a: number;
declare const b: number;
declare const c: number;
declare const list: { x: number; y?: { z: number } };
declare function read(): number;

export const or = [a === b || a < b, a < b || a === b, a === b || a > b, a > b || a === b, a < b || a > b, a > b || a < b];
export const and = [a <= b && a >= b, a >= b && a <= b, a <= b && a !== b, a !== b && a <= b, a >= b && a !== b, a !== b && a >= b];
export const flipped = [a === b || b > a, a < b || b === a, a <= b && b <= a, a >= b && b !== a, a < b || b < a];
export const kept = [a === b && a < b, a <= b || a >= b, a === b || a === b, a < b && a > b, a == b || a < b, a === b || a < c, a === b ?? a < b];
export const members = [list.x === a || list.x < a, list['x'] === a || list.x < a, list.y?.z === a || list.y!.z < a, list.x === list.x || list.x < list.x];
export const calls = [read() === a || read() < a, a + 1 === b || a + 1 < b, (a as number) === b || a < b, (a === b)! || (a < b), (a === b) as boolean || a < b];
export const literals = [a === 1 || a < 1, a === 1 || a < 1.0, 'x' === `x` || 'x' < 'x', 1 === a || a > 1, a === -1 || a < -1];
export const regexps = [/x/ as never === a || /x/ as never < a, a === (/x/ as never) || a < (/x/ as never)];
const pattern = /x/ as unknown as number;
export const regexpNames = [pattern === a || pattern < a, a === pattern || a < pattern];
export const comments = [
	a === b /* lost */ || a < b,
	a /* lost */ === b || a < b,
	(a /* keep */) === b || a < b,
	a === (/* keep */ b) || a < b,
	a === b || a < /* lost */ b,
];
export const precedence = [(a | 0) === b || (a | 0) < b, a === (b, c) || a < (b, c), a === (b = 1) || a < (b = 1), (a, b) === c || (a, b) < c, a === (b === c) as never || a < ((b === c) as never)];
export const operators = [!(a === b || a < b), (a === b || a < b) === true, (a === b || a < b) as boolean, (a === b || a < b) && c, c || a === b || a < b, a <= b && a >= b && c];
export function compact() {
	return(a) === b || a < b;
}
let state = 0
state++
;(a) === b || (a) < b
state++
[a][0] === b || [a][0] < b
export { state };
