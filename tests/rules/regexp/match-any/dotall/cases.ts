// Reported.
export const a1 = /[\s\S]/s;
export const a2 = /[\s\S]/;
export const a3 = /é[\s\S]b[\S\s]/gs;
export const a4 = new RegExp('[\\s\\S]', 's');
// Not reported.
export const b1 = /./s;
export const b2 = /[^]/s;
