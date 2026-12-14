// Reported.
export const a1 = /[\q{a}]/v;
export const a2 = /[\q{a|bc}]/v;
export const a3 = /[\q{ab|c}]/v;
export const a4 = /[\q{a|b}]/v;
export const a5 = /[\q{^|ab}]/v;
export const a6 = /[\q{^}a]/v;
export const a7 = /[^\q{^}]/v;
export const a8 = /[A&&\q{&}]/v;
export const a9 = /[\q{&}&&A]/v;
export const a10 = /[A&&\q{&|ab}]/v;
export const a11 = /[A&&\q{^|ab}]/v;
export const a12 = /[A--\q{a|bc}]/v;
export const a13 = /[\q{a|}]/v;
export const a14 = /[\q{\n|bc}]/v;
export const a15 = /[!\q{!|ab}]/v;
export const a16 = /[\q{!|ab}!]/v;
export const a17 = new RegExp('[\\q{a|bc}]', 'v');
export const a18 = /[\q{a|b|cd}]/v;
// Not reported.
export const b1 = /[\q{abc}]/v;
export const b2 = /[\q{ab|cd|}]/v;
export const b3 = /[\q{a}]/;
export const b4 = /[\q{}]/v;
