// Reported.
export const a1 = /a()b/;
export const a2 = /(?<name>)/;
export const a3 = /(\b)/;
export const a4 = /(^|$)/;
export const a5 = /((?=a))/;
export const a6 = new RegExp('()');
export const a7 = /(a{0})/;
// Not reported.
export const b1 = /(a)/;
export const b2 = /(a|)/;
export const b3 = /(?:)/;
