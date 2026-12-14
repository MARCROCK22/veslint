// Reported.
export const a1 = /x(?=)/;
export const a2 = /x(?!)/;
export const a3 = /(?<=|a)x/;
export const a4 = /(?<!a*)x/;
export const a5 = /(?=(?=a|))/;
export const a6 = /(?=a{0,3})/;
export const a7 = new RegExp('x(?=)');
// Not reported.
export const b1 = /x(?=a)/;
export const b2 = /(?=^|$)/;
export const b3 = /(?=(?=.).*)/;
