// Reported.
export const a1 = /(foo)/;
export const a2 = /(a(b))(?<n>c)/;
export const a3 = /()/;
export const a5 = new RegExp('(a\n\t)');
export const a6 = new RegExp("(\\d)" + '(x)');
// Not reported.
export const b1 = /(?<foo>foo)/;
export const b2 = /(?:foo)(?=a)(?<!b)/;
