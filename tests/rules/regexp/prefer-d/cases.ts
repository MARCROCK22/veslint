// Reported.
export const a1 = /[0-9]/;
export const a2 = /[^0-9]/;
export const a3 = /[0-9]/i;
export const a4 = /[0123456789]/;
export const a5 = /[[0-9]]/v;
export const a6 = /[\w&&0-9]/;
export const a7 = /[\w&&[0-9]]/v;
export const a8 = /[^\D]/;
export const a9 = /[\p{Nd}&&[0-9]]/v;
export const a10 = new RegExp('[0-9]');
export const a11 = /[0-9]\b[\d]/;
// Not reported.
export const b1 = /\d/;
export const b2 = /[0-9a-z]/;
export const b3 = /[0-8]/;
