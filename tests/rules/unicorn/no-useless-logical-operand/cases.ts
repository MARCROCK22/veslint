declare const a: boolean;
declare const b: boolean;
declare const text: string;
declare const maybe: string | undefined;
declare const missing: undefined | number;
declare function read(value?: string): number;
let index = 0;

export const leading = [true && text, false && text, true || text, false || text, true && a && text, false || text || maybe];
export const middle = [text && true && maybe, text || false || maybe, a && true && b, text && false && maybe, text || true || maybe];
export const last = [a && true, a || false, text && true, text || false, (a && b) && true, a && (b && true), a || (text === 'x') || false];
export const only = [true && true, false || false, true && true && true, true || false, false && true];
export const wrapped = [(true as boolean) && text, true! && text, (false as boolean) || text, a && (true as const)];
export const mixed = [true && (text || maybe), false || (text && maybe), true && (text ?? maybe), (a || false) && b, (true && a) || b, true && a || false];
export const comments = [
	true && read(/* keep */ 'left'),
	read(/* keep */ 'left') && true && read('right'),
	false || (read(/* keep */ 'left') || read('right')),
	(/* keep */ false) && read('right'),
	true /* lost */ && text,
	true && /* lost */ text,
	text && /* lost */ true && maybe,
];
export function compact() {
	return(true) && read(/* keep */);
}
export function compactMore() {
	return(true) && read() && text;
}
export function thrown() {
	throw(true) && read(/* keep */) && text;
}
if (text && true) index++;
if (text || false) index--;
while (!(maybe && true)) index++;
export const conditional = text && true ? 1 : 2;
export const negated = [!(text && true), Boolean(text && true), !!(text || false), !(true && text)];
export const callee = [(true && read)(), (false || text.at)(0), (true && String.raw)`x`, (true && (index, read))()];
export const removed = delete (true && (missing as undefined));
export const typeofs = [typeof (true && notDeclared), typeof (true && text), typeof (false || notDeclared as unknown), typeof (true && notDeclared.x)];
export const arrows = [() => true && {}, () => (true && {}), () => true && { a } && b, () => false || function () {}];
let state = 0
state++
true && (index, read)()
state++
true && [1].includes(1)
state++
true && (() => 1)() && a
false || /x/.test(text)
true && function () {}
true && class {}
true && { a }.a
true && { a } && b
export default true && class {};
export const precedence = [true && (a ? 1 : 2), true && (index = 1), true && (() => 1), (true && a) + '', -(true && index), (true && read()) as number, (true && read)!, (true && text).length, (true && a ? 1 : 2)];
export const parens = [(true) && (text), ((true && text)), (true && text) && a, a && (true && text), a || (true && text)];
export function strings() {
	true && 'use strict';
	return true && 'x';
}
for (true && (index = 0); true && index < 1; false || index++) read();
for (const key of true && ['a']) read(key);
