// Reported.
export const a1 = /[\da-z]/;
export const a2 = /[a[0-9\d]x]/v;
export const a3 = /[\d]/;
// Not reported.
export const b1 = /[0-9a-z]/;
export const b2 = /[\D\s]/;
