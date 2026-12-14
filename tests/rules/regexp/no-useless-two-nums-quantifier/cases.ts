// Reported.
export const a1 = /a{1,1}/;
export const a2 = /a{0,0}b{2,2}?/;
export const a3 = /(?:ab){03,3}/;
export const a4 = /[a-z]{10,10}/u;
export const a5 = new RegExp('a{2,2}');
export const a6 = new RegExp('a{2' + ',2}');
export const a7 = /a{1000000000000000000000,1000000000000000000000}/;
// Not reported.
export const b1 = /a{1}/;
export const b2 = /a{1,2}b{2,}/;
export const b3 = /a{2}?/;
