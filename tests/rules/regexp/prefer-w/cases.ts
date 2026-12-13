// Reported.
export const a1 = /[0-9a-zA-Z_]/;
export const a2 = /[^0-9a-zA-Z_]/;
export const a3 = /[0-9a-z_]/i;
export const a4 = /[0-9A-Z_]/i;
export const a5 = /[0-9a-zA-Z_#]/;
export const a6 = /[\da-zA-Z_#]/;
export const a7 = /[0-9a-z_\s]/i;
export const a8 = /[-0-9a-zA-Z_]/;
export const a9 = /[0-9a-z_-]/iu;
export const a10 = /[\w]/;
export const a11 = /[^\W]/;
export const a12 = new RegExp('[0-9a-zA-Z_$]');
export const a13 = new RegExp('[$0-9a-z' + 'A-Z_]');
// Not reported.
export const b1 = /\w/;
export const b2 = /[a-zA-Z_]/;
export const b3 = /[0-9a-z_]/;
export const b4 = /[\w-]/;
