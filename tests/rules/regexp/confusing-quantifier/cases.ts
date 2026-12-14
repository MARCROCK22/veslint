// Reported.
export const a1 = /(a?){5}/;
export const a2 = /(?:a?b*){3,}/;
export const a3 = /(?:a||b)+/;
export const a4 = /(?:a*)+?/;
export const a5 = new RegExp('(?:a?){2,4}');
export const a6 = /(?:(a)|\1){2}/;
export const a7 = /[\q{a|}]{2}/v;
// Not reported.
export const b1 = /(?:a?)*/;
export const b2 = /(?:a+)+/;
export const b3 = /(?:a?){0,5}/;
