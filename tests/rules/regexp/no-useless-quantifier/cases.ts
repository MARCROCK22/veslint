// Reported.
export const a1 = /a{1}/;
export const a2 = /a{1,1}?b/;
export const a3 = /(?:){0,3}x/;
export const a4 = /(?:a?)?/;
export const a5 = /(?:|b)?/;
export const a6 = /(?:\b)+/;
export const a7 = /(?:^){2,}/;
export const a8 = /(?=a)*/;
export const a9 = /()*/;
export const a10 = /\u{1}/;
export const a11 = /(a)(?:\1?)?/;
export const a12 = new RegExp('a{1}');
export const a13 = /\c{1}b/;
// Not reported.
export const b1 = /a{2}/;
export const b2 = /a*/;
export const b3 = /(?:a?)??/;
export const b4 = /(?:\b)?/;
