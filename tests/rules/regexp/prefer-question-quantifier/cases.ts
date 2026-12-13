// Reported.
export const a1 = /a{0,1}/;
export const a2 = /a{0,1}?/;
export const a3 = /(?:a|)/;
export const a4 = /(?:a|b|)x/;
export const a5 = /(?:a||)/;
export const a6 = /(?:|a|)/;
export const a7 = /(?:a|)?/;
export const a8 = /x(?:a{0,1}|)y/;
export const a9 = new RegExp('(?:a|\\d|)');
export const a10 = new RegExp('a{0,1}b');
export const a11 = new RegExp('(?:a' + '|)');
export const a12 = /(?:(?:a|)|b|)/;
// Not reported.
export const b1 = /a?/;
export const b2 = /(?:a|b)/;
export const b3 = /(?:)/;
export const b4 = /(?:|)/;
export const b5 = /(?:a|)+/;
export const b6 = /(?:a|)??/;
export const b7 = /(a|)/;
export const b8 = /(?:|a)/;
