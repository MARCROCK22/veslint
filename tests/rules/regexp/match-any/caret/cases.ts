// Reported.
export const a1 = /[\s\S]/;
export const a2 = /./s;
export const a3 = /a.[\d\D]/s;
export const a4 = /[[\s\S]--[]]/v;
export const a5 = /[\q{a}\s\S]/v;
// Not reported.
export const b1 = /[^]/;
export const b2 = /./;
