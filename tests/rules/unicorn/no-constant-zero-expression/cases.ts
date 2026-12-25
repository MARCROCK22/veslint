declare const a: number;
declare const b: number;
const five = 5;
let changing = 5;

export const times = [a * 0, 0 * a, five * 0, 0 * 5, 5 * 0, -5 * 0, 0 * -5, a * 0.0, a * 0x0, a * -0, (a) * (0), a * 0n as never, 0 * 0];
export const and = [a & 0, 0 & a, five & 0, 0 & 5, a & b, -1 & 0];
export const divide = [0 / a, a / 0, 0 / 5, 0 / -5, 0 / 0, five / 0, 0 / five];
export const kept = [a + 0, a - 0, a | 0, a ^ 0, a % 0, 0 % a, 0 ** a, a << 0, a * 1, a * b, a * '0' as never];
export const comments = [5 * /* keep */ 0, (5 /* keep */) * 0, 5 * 0 /* outside */];
export const nested = [5 * 0 + 1, (5 * 0) * a, 5 * 0 * 0, -(5 * 0), `${5 * 0}`, changing * 0, (5 * 0).toFixed(), 5 * 0 === 0];
export function compact() {
	return(5)*0;
}
export function typeofs() {
	return typeof(5 * 0) + typeof(5)*0;
}
export function thrown() {
	throw(5)*0
}
for (const x of[5 * 0]) changing = x;
export { changing };
