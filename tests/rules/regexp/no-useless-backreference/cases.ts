// Reported.
export const a1 = /(b)(\2a)/;
export const a2 = /(a\1)/;
export const a3 = /\1(a)/;
export const a4 = /(a)|\1/;
export const a5 = /(?:(a)|\1)/;
export const a6 = /(?!(a))\1/;
export const a7 = /(?<=(a)\1)b/;
export const a8 = /(?<=\1(a))b/;
export const a9 = /()\1/;
export const a10 = /(?<n>a\k<n>)/;
export const a11 = /(\b)a\1/;
export const a12 = /(?:(?<n>a)|(?<n>b)|\k<n>)/;
export const a13 = /(?:(?<n>a)|(?<n>b)|(?<n>c))|\k<n>/;
export const a14 = new RegExp('\\1(a)');
// Not reported.
export const b1 = /(a)\1/;
export const b2 = /(?:(a)|b)\1/;
export const b3 = /(?<=\1(a)b)/;
export const b4 = /(?:(?<n>a)|(?<n>b))\k<n>/;
