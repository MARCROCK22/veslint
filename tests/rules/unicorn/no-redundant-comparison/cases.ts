declare let a: number;
declare let b: number;
declare let d: number;
declare const object: { x: number; y?: { z: number }; get value(): number };
declare function change(value?: unknown): boolean;
const limit = 5;
const same = 5;

export const equal = [a === b && a === 1 && b === 1, a === 1 && b === 1 && a === b, a === b && a !== 1 && b !== 1, a === b && a === 1 && 1 === b, a === b && a === d && b === d];
export const bounds = [a === b && a > 1 && b > 0, a === b && a > 0 && b > 1, a === b && a >= 1 && b > 1, a === b && a > 1 && b >= 1, a === b && a < 1 && b < 2, a === b && a <= 1 && b < 1, a === b && a <= 1 && b <= 1, a === b && a > 1 && b < 1, a === b && 1 < a && b > 1, a === b && a > 1 && b !== 1];
export const constants = [a === b && a > limit && b > same, a === b && a > limit && b > 4, a === b && a > (limit as number) && b > 1 + 1, a === b && a > -1 && b > -2, a === b && a > NaN && b > NaN, a === b && a > Infinity && b > 1, a === b && a > a + 1 && b > 0, a === b && a > (1n as never) && b > (0n as never)];
export const disequal = [a === 1 && a !== b && b !== 1, a !== b && a === 1 && b !== 1, b !== 1 && a === 1 && b !== a, a === 1 && a !== b && b !== 2, a !== b && b === 1 && a !== 1, a !== b && a === 1 && 1 !== b, a !== b && a === d && b !== d];
export const chains = [a === b && b === d && a === 1 && d === 1, a === b && d === object.x && b === d && a === 1 && object.x === 1, a === a && a === 1 && a === 1, a === b && a === 1 && (b === 1 || b === 2)];
export const kept = [a === b && a === 1, a === 1 && b === 1, a === b || a === 1 && b === 1, a == b && a === 1 && b === 1, a === b && a === 1 && b == 1, a === object.y?.z && a === 1 && b === 1, a === b && change(a === 1) && b === 1];
export const effects = [
	a === b && a === 1 && change() && b === 1,
	a === b && a === 1 && (b = 2) === 2 && b === 1,
	a === b && a === 1 && b++ === 1 && b === 1,
	a === b && a === 1 && String.raw`x` && b === 1,
	change() && a === b && a === 1 && b === 1,
	a === b && a === 1 && b === 1 && change(),
	change() && a === b && a === 1 && b === 1 && change(),
];
export const members = [object.x === a && object.x === 1 && a === 1, object.value === a && a === 1 && object.value === 1, object['x'] === a && a === 1 && object.x === 1, a === b && a === 1 && (b as number) === 1, a === b && a === 1 && (b === 1) as boolean, a === b && a === 1 && b! === 1];
export const comments = [
	a === b && a === 1 /* lost */ && b === 1,
	a === b && a === 1 && /* lost */ b === 1,
	a === b && a === 1 && b === 1 /* outside */,
	a === 0 && a === b /* lost */ && a >= 0 && b > 1,
	a > 0 /* lost */ && b > 1 && a === b,
];
export const parens = [(a === b) && (a === 1) && (b === 1), a === b && (a === 1 && b === 1), (a === b && a === 1) && ((b) === 1), (a > 0) && (b > 1) && a === b, a > 0 && (b > 1 && a === b), !(a === b && a === 1 && b === 1), (a === b && a === 1 && b === 1) ? 1 : 2];
export const nested = [(a === b && a === 1 && b === 1) || (a === b && a === 2 && b === 2), a === b && (a === 1 || (a === d && a === 2 && d === 2)) && b === 1];
let state = 0
state++
a > 0 && (b > 1) && a === b
state++
a > 0 && [b][0] > 1 && b > 1 && a === b
state++
a > 0 && /x/.test('x') && b > 1 && a === b
if (a === b && a === 1
	&& b === 1) state++;
export { state };
