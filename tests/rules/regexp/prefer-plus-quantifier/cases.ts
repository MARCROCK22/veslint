// Reported.
export const a1 = /a{1,}/;
export const a2 = /a{1,}?/;
export const a3 = /(?:ab){1,}[a-z]{1,}/u;
export const a4 = new RegExp('a{1,}');
export const a5 = new RegExp('a' + '{1,}');
export const a6 = new RegExp("\\d{1,}?b", 'g');
const owned = 'a{1,}';
export const a7 = new RegExp(owned);
// Not reported.
export const b1 = /a+/;
export const b2 = /a+?/;
export const b3 = /a{1,2}b{2,}c?/;
export const b4 = /a{,1}/;
