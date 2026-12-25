declare const a: string;
declare const b: string;
declare const object: { x: { y?: string }; list: string[]; a: string };
declare const key: 'x';
declare function f(...args: unknown[]): string;

export const simple = [a && a, a || a, a ?? a, a && b && a, a && a && b, b && a && a, a || b || b, a && (a && b), a && (b && b), a && a || a, a || a && a, (a && b) && b, (a || b) && b];
export const wrapped = [a && (a as string), (a as string) && a, a! && a, (a) && (a), (a && b)! && b, (a && b as string) && b];
export const members = [object.x && object.x, object.x.y || object.x.y, object['x'] && object.x, object[key] || object[key], object[`x`] || object['x'], object.x?.y && object.x?.y, object.list[0] || object.list[0], object.list[f() as never] || object.list[f() as never], object[(key as 'x')] && object[key], b && object.x && object.x];
export const kept = [f() && f(), a && b, 1 && 1, 'a' || 'a', !a && !a, a.length && b.length, [] && [], `a` && `a`];
export const comments = [
	a /* lost */ && a,
	a && /* lost */ a,
	(a /* keep */) && a,
	(/* keep */ a && b) && b,
	a /* keep */ && b && b,
	object.x /* lost */ && object.x,
];
export const contexts = [(f && f)(), (object.x && object.x)!.y, (f || f)`x`, delete (object.x && object.x), typeof (a && a), !(a && a), (a && a) + '', (a && a) as string, (a || a).length, (a || a) ? 1 : 2];
export class Base { value = 1 as number; read() { return this && this; } readValue() { return this.value || this.value; } }
export class Derived extends Base { override read() { return super.read && super.read as never; } }
export function compact() {
	return(a)&&a;
}
let state = 0
state++
;(a) || a
state++
a || b || b || b
if (a || a) state++;
export { state };
