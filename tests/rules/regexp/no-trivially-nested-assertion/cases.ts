// Reported.
export const a1 = /(?=$)/;
export const a2 = /(?!$)/;
export const a3 = /(?=\b)a/;
export const a4 = /(?!\b)a/;
export const a5 = /(?!\B)a/;
export const a6 = /(?!(?=a|b))/;
export const a7 = /(?!(?<!a))/;
export const a8 = /(?<=(?!(a)))/;
export const a9 = /(?<!(?<=a))/;
export const a10 = /(?=(?=a)){2}/;
export const a11 = /(?=(?=(?!a)))/;
export const a12 = new RegExp('(?=$)');
// Not reported.
export const b1 = /(?=$a)/;
export const b2 = /(?!^)/;
export const b3 = /(?!(?!(a)))/;
export const b4 = /(?!$|a)/;
export const b5 = /(?:(?=$))*/;
