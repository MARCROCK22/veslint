// Reported.
export const a1 = /a{0,}/;
export const a2 = /a{0,}?/;
export const a3 = /(?:ab){0,}[a-z]{0,}/u;
export const a4 = new RegExp('a{0,}');
export const a5 = new RegExp('a' + '{0,}');
export const a6 = new RegExp("\\d{0,}?b", 'g');
const owned = 'a{0,}';
export const a7 = new RegExp(owned);
// Not reported.
export const b1 = /a*/;
export const b2 = /a*?/;
export const b3 = /a{1,2}b{2,}c?/;
export const b4 = /a{,1}/;
