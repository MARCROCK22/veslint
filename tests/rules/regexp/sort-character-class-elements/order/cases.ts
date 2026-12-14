// Reported.
export const a1 = /[\p{L}a]/u;
export const a2 = /[a\s]/;
export const a3 = /[\q{a}b\p{L}]/v;
export const a4 = /[[a]\q{a}]/v;
// Not reported.
export const b1 = /[\s\w\da\p{L}]/u;
