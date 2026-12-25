declare const a: number;
declare const b: number;
declare const text: string;
declare const date: Date;
declare const other: Date;
declare const big: bigint;
declare function read(name?: string, value?: number): number;

export const right = [a - b > 0, a - b >= 0, a - b < 0, a - b <= 0, a - b === 0, a - b !== 0, a - b == 0, a - b != 0];
export const left = [0 > a - b, 0 >= a - b, 0 < a - b, 0 <= a - b, 0 === a - b, 0 !== a - b, 0 == a - b, 0 != a - b];
export const kept = [a - b > 1, a - b > 0n as never, a + b > 0, 0 - a > b, a - b > -0, a - b > 0.0, a - b > 0x0, a - (b > 0 as never), a > 0, a - b instanceof Number];
export const constants = [3 - 2 === 0, 3 - 2 >= 0, 0 <= 5 - 3, Infinity - Infinity === 0, Number.POSITIVE_INFINITY - Number.POSITIVE_INFINITY >= 0, Number.MAX_VALUE - 1 >= 0, 1 - a >= 0];
export const types = [text.length - b > 0, (text as never) - b > 0, (date as never) - (other as never) > 0, date.getTime() - other.getTime() > 0, big - 1n > 0, Number(a) - Number(b) > 0, +text - +text < 0];
export const comments = [
	Number(read('left', a) /* keep */) - Number(read('right', b)) > 0,
	0 > Number(read('left', a)) - Number(read('right', b) /* keep */),
	a /* lost */ - b > 0,
	(a /* keep */) - b > 0,
	a - b /* lost */ > 0,
	('1' /* keep */ + '0' as never) - ('5' as never) > 0,
	Number./* keep */POSITIVE_INFINITY - Number.POSITIVE_INFINITY >= 0,
];
export function compact() {return(0) < Number(read(/* keep */)) - Number(b);}
export function compactSuggestion() {return(0) < read(/* keep */) - b;}
export const parens = [(a - b) > 0, ((a) - (b)) > 0, 0 < (a - b), (a - b - 1) > 0, a - (b - 1) > 0, a * 2 - b * 2 > 0, (a | 1) - (b | 1) > 0, (a, b) - (b, a) > 0];
export const operators = [!(a - b > 0), (a - b > 0) === true, a - b > 0 && b, a - b > 0 ? 1 : 2, (a - b > 0) as boolean, typeof (a - b > 0)];
export const chained = [a - b > 0 === true, a - b - (b - a) > 0];
let state = 0
state++
;(a) - b > 0
state++
0 < [a][0] - b
state++
0 < (a) - b
0 < {}.toString.length - b
0 < function () {}.length - b
export const arrow = [() => 0 < {}.toString.length - b, () => ({}).toString.length - b > 0];
for (let i = a; i - b > 0; i--) state++;
export const sorted = [a, b].sort((x, y) => x - y > 0 ? 1 : -1);
export { state };
