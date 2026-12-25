declare const a: boolean;
declare const b: boolean;
declare const c: boolean;
declare const d: boolean;
declare const text: string;
declare const count: number;
declare const object: { a: boolean; b?: { c: boolean }; list: string[] };
declare function isFoo(value: unknown): boolean;
declare function f(value: unknown): void;
let index = 0;

export const deMorgan = [!(a && b), !(!a && b), !(!a && !b), !(a || !b), !(!a || !b), !(text !== 'x' && count !== 1), !(text === 'x' && !b), !(a !== b || !c), !(!text && !count), !(a ?? b)];
if (!(!text && !count)) index++;
if (!(!text || count !== 1)) index++;
while (!(!text && count)) index++;
export const inConditional = !(!text && !count) ? 1 : 2;
export const wrappedNegation = [!!(!a && !b), !(!(!a && !b) && c), !(!a && !b) && c, c && !(!a && !b), c || !(!a && !b), !(!a && !b) ?? c, -!(!a && !b), typeof !(!a && !b), (!(!a && !b)) as boolean, !(!a && !b)!];
export const negationText = [!(!(a) && !(b)), !((!a) && (!b)), !(!(a && b) && !c), !(!a && (b, c)), !(!a && b > c), !(!(a as boolean) && !b!), !(!a && (() => 1)), !(!a && !(a ? b : c))];
export const deMorganComments = [!(!a && /* keep */ !b), !/* keep */(!a && !b), !(!a && !b) /* outside */];
export function compactNegation() {
	return!(!a && !b);
}
export function newlineNegation() {
	return !
		(!a && !b);
}
export function newlineGrouped() {
	return (!
		(!a && !b));
}
export function thrownNegation() {
	throw !
		(!a || b !== c)
}
export const membership = [!(!('a' in object) && !b), !(!a && !('a' in object))];
for (let i = !(!('a' in object) && !b); index < 1; index++) f(i);

export function absorption(p: boolean, q: boolean, s: string) {
	const values = [p || (p && q), p && (p || q), p || (q && p), p && (q || p), (p && q) || p, (p || q) && p, (q && p) || p, (q || p) && p];
	const strings = [s || (s && q), s || (q && s), (s && q) || s, 'x' || ('x' && q), (`x` && q) || `x`];
	const unsafe = [p || (isFoo(q) && p), (p && isFoo(q)) || p, p || (p && isFoo(q)), p || (object.a && p), object.a || (object.a && q)];
	const wrapped = [(p as boolean) || (p && q), p! || (q && p!), p || ((p && q) as boolean)];
	const outer = [p || (c && p), (p && c) || p, p || (!q && p), p || (!c && p), p || ('x' && p), p || (undefined && p), p || (NaN && p)];
	if (s || (s && q)) index++;
	if (s || (q && s)) index++;
	if (!(s || (s && q))) index++;
	const commented = [p || (p /* keep */ && q), (/* keep */ p) || (p && q)];
	(f || (f && f))(1);
	return p||(p&&q);
}
export function returnAbsorption(p: boolean, q: boolean) {
	return(p)||(p&&q);
}
export const longTerm = [`a
b` || (`a
b` && a), '\u200f' || ('\u200f' && a), '‏' || ('‏' && a), 'é' || ('é' && a)];

export const factoring = [(a && b) || (a && c), (a || b) && (a || c), (a && b && c) || (a && d), (a && b) || (a && c && d), a && b || a && c];
export const factoringAround = [d || (a && b) || (a && c), (a && b) || (a && c) || d, d || (a && b) || ((a && c) || d), d || ((a && b) || (a && c)), (d && c) || (a && b) || (a && c), (d || (a && b)) || (a && c)];
export const factoringSame = [(a && b) || (a && b), (a && b) || (c && a), (a && b) || (b && a), (a ?? b) || (a ?? c), a || (a && b) || (a && c)];
export const factoringNonBoolean = [(text && a) || (text && b), (a && text) || (a && b)];
if ((text && a) || (text && b)) index++;
if ((text === 'x' && a) || (text === 'x' && b)) index++;
if ((isFoo(text) && a) || (isFoo(text) && b)) index++;
if (d || (isFoo(text) && a) || (isFoo(text) && b && c)) index++;
if ((Array.isArray(text) && a) || (Array.isArray(text) && b)) index++;
if ((Number.isInteger(count) && a) || (Number.isInteger(count) && b)) index++;
if ((Array.isArray(f(1)) && a) || (Array.isArray(f(1)) && b)) index++;
if ((Array?.isArray(text) && a) || (Array?.isArray(text) && b)) index++;
if ((object.b?.c && a) || (object.b?.c && b)) index++;
if ((object.a && a) || (object.a && b)) index++;
if ((object['a'] && a) || (object.a && b)) index++;
if ((object.list[index] && a) || (object.list[index] && b)) index++;
if (('a' in object && a) || ('a' in object && b)) index++;
if ((object instanceof Object && a) || (object instanceof Object && b)) index++;
if ((!a && b) || (!a && c)) index++;
if ((-count && b) || (-count && c)) index++;
if ((typeof text === 'x' && b) || (typeof text === 'x' && c)) index++;
if ((`x` && b) || (`x` && c)) index++;
if ((`${text}` && b) || (`${text}` && c)) index++;
if ((a && (b, c)) || (a && c)) index++;
if (((a) && b) || ((a) && c)) index++;
if (((a as boolean) && b) || (a && c)) index++;
if ((a && b /* keep */) || (a && c)) index++;
if (!((a && b) || (a && c))) index++;
if ((a && b) || (a && c) && d) index++;
export const factoringOperators = [((a && b) || (a && c)) === true, ((a && b) || (a && c)) as boolean, ((a && b) || (a && c)) && d, d && ((a && b) || (a && c)), [...[(a && b) || (a && c)]], (d || (a && b) || (a && c)) ? 1 : 2];
export function compactFactoring() {
	return(a && b) || (a && c);
}
let state = 0
state++
;(a && b) || (a && c)
export { state };
