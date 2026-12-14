// Reported.
export const a1 = /(a)?b\1/;
export const a2 = /((a)|c)+b\2/;
export const a3 = /(?:(a)|b)\1/;
export const a4 = /(?<n>a)*\k<n>/;
export const a5 = /(?=(a)|b)\1/;
export const a6 = new RegExp('(a)?\\1');
// Not reported.
export const b1 = /(a)b\1/;
export const b2 = /(?:(a)\1)*/;
export const b3 = /\1(a)/;
export const b4 = /(a)?(?:b)/;
