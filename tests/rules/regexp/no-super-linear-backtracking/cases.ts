// Reported.
/\b(?:\d+|\w+)*\b/.test('a');
/a*a*$/.test('a');
export const a3 = /(?:a+)+$/;
/(?:a+b?)+$/.test('a');
export const a5 = /^\s*(\w+)\s*=\s*(.*?)\s*$/;
export const a6 = /(?:.|\s)*x/;
export const a7 = /\s+$|a*\w+:/i;
export const a8 = /'(?:\\'|.)*?'/;
/(?:\w*\d*)+$/iu.exec('a');
export const a10 = /([a-z]+)*\1$/g;
export const a11 = new RegExp('a*a*$');
export const a12 = new RegExp('a*' + 'a*$');
export const a13 = /[ab]*[^b]*c/;
export const a14 = /(?<=(?:a+)+)b/;
export const a15 = /(?:[\q{ab}]+a*)+$/v;
// Not reported.
export const b1 = /a*b*$/;
export const b2 = /\w+\d{4}/;
export const b3 = /(?:ab)+/;
export const b4 = /regexp/;
