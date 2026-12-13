// Reported.
export const a1 = /[a-a]/;
export const a2 = /[a-b]/;
export const a3 = /[a-a-z]/;
export const a4 = /[,--b]/;
export const a5 = /[a-b-]/;
export const a6 = /[\x41-\x42]/;
export const a7 = /[\xa-a]/;
export const a8 = /[\u12a-b]/;
export const a9 = /[^a-ab-c]/;
export const a10 = /[[a-b]--[a-a]]/v;
export const a11 = /[👍-👎]/u;
export const a12 = new RegExp('[a-b]');
export const a13 = new RegExp('[\\n-\\v]');
export const a14 = new RegExp('[' + 'a-a' + ']');
export const a15 = /[\x-x]/;
// Not reported.
export const b1 = /[a-c]/;
export const b2 = /[ab]/;
export const b3 = /[\d-\w]/;
