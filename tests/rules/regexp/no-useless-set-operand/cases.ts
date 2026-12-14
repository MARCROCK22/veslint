// Reported.
export const a1 = /[\w--\s]/v;
export const a2 = /[\w&&\d]/v;
export const a3 = /[\w&&\s]/v;
export const a4 = /[^\w&&\s]/v;
export const a5 = /[\w&&[\d\s]]/v;
export const a6 = /[\w&&[^\d\s]]/v;
export const a7 = /[\w--[\d\s]]/v;
export const a8 = /[\w--\d--\s]/v;
export const a9 = /[\d--\w]/v;
export const a10 = /[^\d--\w]/v;
export const a11 = /[\w--[\d\q{foo|bar}]]/v;
export const a12 = /[\w--[\d\q{foo}]]/v;
export const a13 = /[[\w\q{foo}]&&[\d\q{a|bb}\s]]/v;
export const a14 = /[\w&&[a-z[^a]]]/v;
export const a15 = new RegExp('[\\w--\\s]', 'v');
export const a16 = /[\d--\w--a]/v;
// Not reported.
export const b1 = /[\w--\d]/v;
export const b2 = /[\w&&[a-z]&&[^aeiou]]/v;
export const b3 = /[ab]/v;
export const b4 = /[\w--a]/v;
