declare const maybe: any;
declare const list: string[];
export const a1 = maybe.replace(/(a)b/, '$1c');
export const a2 = maybe.b.replace(/a(b)/, 'c$1');
export const a3 = (list as any).replace(/a(b)/, 'c$1');
export function f(x) { return x.replace(/a(b)/, 'c$1'); };
