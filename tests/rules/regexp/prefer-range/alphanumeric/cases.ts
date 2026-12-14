// Reported (as the option allows).
export const a1 = /[abcd]/;
export const a2 = /[a-cd-f]/;
export const a3 = /[ABCD abcd 0123]/;
export const a4 = /[dxabyc]/;
export const a5 = /[^1234a]/;
export const a6 = /[\x61bcd]/;
export const a7 = new RegExp('[abcd]');
export const a8 = new RegExp('[ab' + 'cd]');
export const a9 = new RegExp("[ab\x63d]");
export const a10 = /[[abcd]--[wxyz]]/v;
export const a11 = /[!"#$]/;
export const a12 = /[あいうえお]/;
export const a13 = /[XYZ[\\]^_`abc]/;
export const a14 = /[😀😁😂😃]/u;
export const a15 = /[a-fc-hk]/;
export const a16 = /[abd-fgz]/i;
// Not reported.
export const b1 = /[abc]/;
export const b2 = /[a-d]/;
export const b3 = /[acegik]/;
export const b4 = /abcd/;
