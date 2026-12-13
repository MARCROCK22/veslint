// Reported.
export const a1 = 'abc'.replace(/a/g, '$');
export const a2 = 'abc'.replaceAll(/a/g, "x$ y$z $0");
export function f(s: string, re: RegExp): string {
  return s.replace(re, '$ $$ $& $1 $<a> $');
}
export const a3 = 'abc'.replace(new RegExp('a'), '\x24');
export const a4 = `abc`.replace(/(a)/, '$2$<$`$\'');
// Not reported.
export const b1 = 'abc'.replace(/a/g, '$$');
export const b2 = 'abc'.replace('a', '$');
export const b3 = 'abc'.replace(/a/g, `$`);
export const b4 = 'abc'.replace(/a/g, () => '$');
declare const other: { replace(a: RegExp, b: string): string };
export const b5 = other.replace(/a/, '$');
