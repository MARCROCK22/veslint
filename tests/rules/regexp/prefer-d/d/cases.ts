// Reported.
export const a1 = /[0-9a-z]/;
export const a2 = /[^0-9.-]/;
export const a3 = /[\x30-\x39a]/;
export const a4 = new RegExp('[a0-9]');
// Not reported.
export const b1 = /[\da-z]/;
