// Reported.
export const a1 = /a{0}/;
export const a2 = /a{0,0}?b/;
export const a3 = /ab{0}c/;
export const a4 = /(?:a|b(c)){0}/;
export const a5 = /\1a{0}1(a)/;
export const a6 = /\x4a{0}1/;
export const a7 = new RegExp('a{0}');
export const a8 = /(?:a{0})/;
// Not reported.
export const b1 = /a*/;
export const b2 = /a{0,1}/;
