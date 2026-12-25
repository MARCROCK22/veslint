declare const a: { b?: number; c?: number; d?: { e?: number; f?: number }; [key: string]: unknown } | undefined;
declare const key: string;
declare function f(): { b?: number; c?: number };

export const and = [a?.b && a?.c, a?.b && a!.c, a!.b && a?.c, a?.b && a?.['c'], a?.b && a?.[key], a?.d?.e && a.d?.f, a?.d?.e && a?.d?.f, a?.b && a?.c && a?.d, a && a?.b, a?.b && (a?.c), a?.b && (a?.c as number)];
export const or = [a?.b || a!.c, a!.b || a?.c, a?.b || a?.c, a!.b || a!.c, a?.b || a!['c'], a?.['b'] || a![key], a!['b'] || a?.['c'], a?.d?.e || a!.d!.f, a?.d!.e || a?.d?.f, a?.b || a!.c || a!.d, (a?.b || a!.c) || a?.d];
export const kept = [a?.b ?? a!.c, a?.b && key?.length, f()?.b && f()?.c, a?.b && a?.c?.toFixed(), a?.b === 1 && a?.c, a?.b && !a?.c, a?.b.toFixed() && a?.c, [1]?.at && [1]?.length, a?.b || key.length];
export const comments = [
	a?.b && a/* lost */?.c,
	a?.b && a?./* lost */c,
	a?.b && /* keep */ a?.c,
	a?.b || a!/* lost */.c,
	a?.b || a![/* keep */ 'c'],
	a?.b && a?.[/* keep */ 'c'],
	a?.b && a?./* lost */['c'],
	a?.b && (a /* lost */)?.c,
];
export const wrapped = [a?.b && (a as { c: number })?.c, (a?.b)! && a?.c, a?.b || (a!.c as number), a?.b && (a?.c)!, a?.b && (a)?.c, a?.b || (a!).c];
export class Base {
	b?: number;
	c?: number;
	d?: Base;
	read() {
		return [this?.b && this?.c, this.b || this?.c, this?.b || this.c, this.d?.b && this.d?.c];
	}
}
export class Derived extends Base {
	override read() {
		return [super.b as number || super.c as number, 1];
	}
}
export const spaced = a?.b && a
	?.c;
export const computed = [a?.[key] && a?.[key + 'x'], a?.[`${key}`] || a![`${key}`], a?.d?.['e'] && a?.d?.['f'], a?.['d']?.e && a?.d?.f];
