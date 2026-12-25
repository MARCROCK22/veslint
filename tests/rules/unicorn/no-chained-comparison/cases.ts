declare const a: number;
declare const b: number;
declare const c: number;
declare const d: number;
declare const flag: boolean;
declare const object: { x: number };
declare function read(value?: unknown): number;

export const ordering = [a < b < c, a <= b <= c, a > b > c, a < b <= c, a < b > c, (a < b) < c, a < (b < c), (a < b) < (c < d), a < b < c < d];
export const equality = [a === b === c, a === b !== c, a == b == c, a === (b === c), (a === b) === (c === d), a === b === flag, a === b === true, true === (a === b), a !== b !== c];
export const mixed = [a < b === c, a === b < c, (a < b) === flag, (a < b) < true, (a > 0) !== Boolean(b), a < b == c, flag === (a < b), (a in object) === (b in object)];
export const comments = [
	read(/* keep */) < b < c,
	a < /* lost */ b < c,
	a < b /* lost */ < c,
	(a /* keep */) < b < c,
	a < b < (/* keep */ c),
	a < (/* lost */ b) < c,
];
export const effects = [a < read() < c, read() < b < read(), a < object.x < c, a < b++ < c, a < (b as number) < c, a < -b < c];
export const operators = [a === (b < c < d), a < b < c === true, (a < b < c) === true, !(a < b < c), a < b < c && d, a < b < c || d, a < b < c ?? d, (a < b < c) ?? d, a < b < c ? 1 : 2, a < b < c as boolean, a < b < c satisfies boolean, (a < b < c)!, `${a < b < c}`];
export const parens = [(a < b) < c, ((a) < (b)) < (c), (a < (b)) < c, ((a < b)) < c, (a | 0) < (b | 0) < (c | 0)];
export const start = [() => ({} as never) < a < b, () => ({}.toString.length < a < b)];
({}).toString.length < a < b;
(function () {}).length < a < b;
let state = 0
state++
;[a][0] < b < c
if (a < b < c) state++;
while (a === b === c) state++;
export const functionCall = read(a < b < c);
export { state };
