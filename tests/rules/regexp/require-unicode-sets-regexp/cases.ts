// Reported.
export const a1 = /a/;
export const a2 = /a/u;
export const a3 = /[a-z]/giu;
export const a4 = /[\W]/iu;
export const a5 = /[^\W\d]/iu;
export const a6 = /[^\P{Lu}]/iu;
export const a7 = /[&&]/u;
export const a8 = /[(]/u;
export const a9 = /[a\-b]/u;
export const a10 = /[[]/u;
export const a11 = /\p{L}/gu;
export const a12 = new RegExp('a');
export const a13 = new RegExp('a', 'u');
export const a14 = new RegExp('[a(]', 'u');
const flags = 'u';
export const a16 = new RegExp('a', flags);
// Not reported.
export const b1 = /a/v;
export const b2 = new RegExp('a', 'v');
export const b3 = new RegExp('a', String(Math.random()));
