// Top-level groups.
export const a1 = /(?:abcd)/.test('a');
export const a2 = /(?:abcd)/;
export const a3 = /(?:abcd)/.source;
export const a4 = /(?:a|b)/.exec('a');
const partial = /(?:a|b)/;
export const a5 = new RegExp(partial.source + 'c');
export const a6 = 'a'.replace(/(?:a|b)/, '');
export const a7 = new RegExp('(?:ab)').test('a');
// Reported.
export const b1 = /(?:ab)c/;
export const b2 = /a(?:b|(?:c|d)|e)/;
export const b3 = /(?:a)+/;
export const b4 = /(?:[a-z])?x/;
export const b5 = /a(?:b(?:c))/;
export const b6 = /((?:ab))/;
export const b7 = /(?=(?:a|b))/;
export const b8 = /(?:(?:a|b))+/;
export const b9 = /x(?:\d)1/;
export const b10 = new RegExp('x(?:\\d)y');
export const b11 = /(?:a)|(?:b)/;
export const b12 = /(?:(a))b/;
// Not reported.
export const c1 = /(?:ab)+/;
export const c2 = /(?:a+)+/;
export const c3 = /(?:a|b)c/;
export const c4 = /(?:)/;
export const c5 = /x(?:)y/;
export const c6 = /\0(?:1)/;
export const c7 = /(.)\1(?:2)/;
export const c8 = /a(?:{)2}/;
export const c9 = /\x4(?:1)/;
export const c10 = /(?:a|b)+/;
