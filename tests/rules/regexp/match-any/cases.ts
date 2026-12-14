// Reported.
export const a1 = /[\S\s]/;
export const a2 = /[^]/;
export const a3 = /[\d\D]/;
export const a4 = /[\w\W]/g;
export const a5 = /[\0-￿]/;
export const a6 = /[\p{ASCII}\P{ASCII}]/u;
export const a7 = /[[\s\S]&&[\s\S]]/v;
export const a8 = new RegExp('[^]');
export const a9 = /[\S\s]a[^]/s;
// Not reported.
export const b1 = /[\s\S]/;
export const b2 = /./s;
export const b3 = /./;
export const b4 = /[^\s]/;
export const b5 = /[\s\S\q{ab}]/v;
