declare const text: string;
export const a1 = text.replace(/(a)b/, '$1c');
export const a2 = text.replace(/a(b)/g, 'c$1');
export const a3 = text.replace(/(a)b(c)/, '$1$2');
