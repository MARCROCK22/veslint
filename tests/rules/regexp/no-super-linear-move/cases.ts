// Reported.
export const a1 = /a*b/;
export const a2 = /\s+$/;
export const a3 = /(?:(?=a)[a-z]+|b*)c/;
export const a4 = /\w*(?:x|y)/i;
export const a5 = /(?:ab|cd)*e/;
export const a6 = /(?:a|b|\d)+$/u;
export const a7 = /"[^"]*"|a+b/;
export const a8 = /(?<=a*)b+c/;
export const a9 = /(?:a{2,}|b)c/;
export const a10 = new RegExp('a*b');
export const a11 = /[a-z]*?\d/i;
export const a12 = /(?:a(?!b))+c/;
export const t1 = 'a'.replace(/\s+$/, '');
export const a14 = /(?:(?!x)\p{L})+-/u;
export const a15 = /(?:a\b|b)+-/;
// refa chooses the flags of the attack string.
export const c1 = /(?!\d)\w+(?=\s*\()/;
export const c2 = /(?!\d)\w+(?=\s*\()/i;
export const c3 = /[A-Za-z][A-Za-z0-9]*(?=\()/;
export const c4 = /[-_a-z\xA0-￿][-\w\xA0-￿]*(?=\s*:)/i;
export const c5 = /[\wſ]*b/iu;
export const c6 = /[\d.-]+(?=,)/;
export const c7 = /[a-f\d]+(?=,)/;
export const c8 = /(?!\d)[$\w]*(?=,)/v;
// Not reported.
export const b1 = /a*/;
export const b2 = /a*b/y;
export const b3 = /^\s+x/;
export const b4 = /a{1,5}b/;
export const b5 = /(a)\1*b/;
export const b6 = /(?:)*a/;
