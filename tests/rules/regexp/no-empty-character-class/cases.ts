// Reported.
export const a1 = /[]/;
export const a2 = /a[]b/;
export const a3 = /[^\s\S]/;
export const a4 = /[^\d\D]/u;
export const a5 = /[^\0-￿]/;
export const a6 = /[a&&b]/v;
export const a7 = /[[a-z]--\w]/v;
export const a8 = /[[]]/v;
export const a9 = new RegExp('[]');
// Not reported.
export const b1 = /[^]/;
export const b2 = /[a]/;
export const b3 = /[\q{}]/v;
export const b4 = /[a&&a]/v;
