declare const text: string;
declare const anything: any;
// Reported.
export const a1 = text.replace(/a(?<foo>b)c/, '_$1_');
export const a2 = text.replaceAll(/(?<foo>a)(b)(?<bar>c)/g, "$1$2$3$01");
const re = /(?<foo>a)/;
export const a3 = text.replace(re, '$1') + text.replace(re, 'x$1');
export const a4 = 'a'.replace(new RegExp('(?<foo>a)'), '$1');
export const a5 = text.replace(/(?<foo>a)/, '\x241');
// Not reported.
export const b1 = text.replace(/(?<foo>a)/, '$<foo>');
export const b2 = text.replace(/(a)/, '$1');
export const b3 = text.replace(/(?<foo>a)/, '$2$$1$0');
export const b4 = anything.replace(/(?<foo>a)/, '$1');
export const b5 = text.replace(/(?<foo>a)/, '$' + '1');
export const b6 = text.replace(/a/, '$1');
