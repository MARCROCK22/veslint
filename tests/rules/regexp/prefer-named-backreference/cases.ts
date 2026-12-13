// Reported.
export const a1 = /(?<foo>a)\1/;
export const a2 = /(?<foo>a)(b)\1\2/;
export const a3 = /\1(?<foo>a)/u;
export const a4 = new RegExp('(?<foo>a)\\1');
export const a5 = new RegExp("(?<foo>a)" + "\\1");
// Not reported.
export const b1 = /(a)\1/;
export const b2 = /(?<foo>a)\k<foo>/;
export const b3 = /(?:(?<n>a)|(?<n>b))\k<n>/;
