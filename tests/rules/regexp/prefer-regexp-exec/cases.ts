declare const text: string;
declare const maybe: string | undefined;
declare const search: RegExp;
// Reported.
export const a1 = text.match(/a/);
export const a2 = 'a'.match(search);
export const a3 = `a`.match('a');
export const a4 = maybe?.match(/a/i);
export const a5 = text.match(new RegExp('a', 'i'));
export function generic<T extends string>(t: T): unknown {
  return t.match(/a/);
}
export const a6 = (text + 'a').match(/a/u)?.[0];
// Not reported.
export const b1 = text.match(/a/g);
const global = /a/gi;
export const b2 = text.match(global);
export const b3 = text.match(new RegExp('a', 'g'));
declare const other: { match(a: RegExp): boolean };
export const b4 = other.match(/a/);
export const b5 = text['match'](/a/);
export const b6 = text.matchAll(/a/g);
