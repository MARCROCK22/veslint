// Reported.
export const a1 = /a{3}?/;
export const a2 = /a{3,3}?b/;
export const a3 = /a+?b+/;
export const a4 = /[\s\S]+?|a*?b/;
export const a5 = /a*?$/;
export const a6 = /(?:ab)+?[^a]/;
export const a7 = /(?<=b+?a)c/;
export const a8 = /[\q{aa|ab}]+?b/v;
export const a9 = new RegExp('a+?b');
// Not reported.
export const b1 = /a*?/;
export const b2 = /a+?a/;
export const b3 = /a*b/;
export const b4 = /a??[ab]/;
