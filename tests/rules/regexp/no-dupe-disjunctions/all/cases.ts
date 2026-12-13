export const a1 = /(?:a+|[ab]c?)$/;
export const a2 = /(?:a+|[ab]c?)+$/;
export const a3 = /(?:\p{Lu}\p{L}*|[A-Z]\w*):/u;
export const a4 = /(?:a|[ab])x/;
export const a5 = /(?:a|[ab])+x/;
export const a6 = /(?:(a)|[ab])x/;
export const a7 = /(?:a|\wa?)x/;
export const a8 = /a|aa/;
export const a9 = /(?:a|aa)$/;
export const a10 = /(?:ab?|ac?)d/i;
export const a11 = /(?:a|b(?=c)|\w)d/;
const part = /(?:ac?|\wb?)a|ac/;
export const whole = new RegExp('^(?:' + part.source + ')+$');
const prefix = /x|xy/;
export const longer = new RegExp(prefix.source + 'b');
// Not reported.
export const b1 = /a|b/;
