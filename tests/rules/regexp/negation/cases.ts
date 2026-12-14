// Reported.
export const a1 = /[^\d]/;
export const a2 = /[^\D]x/;
export const a3 = /[^\w]/;
export const a4 = /[^\S]/;
export const a5 = /[^\p{ASCII}]/u;
export const a6 = /[^\P{Script=Hiragana}]/u;
export const a7 = /[^\P{Lowercase_Letter}]/iu;
export const a8 = /[^\p{Ll}]/iv;
export const a9 = /[^[^abc]]/v;
export const a10 = /[^[^a&&b]]/v;
export const a11 = /[^[^\q{a|b}]]/v;
export const a12 = new RegExp('[^\\s]');
// Not reported.
export const b1 = /[^\d\w]/;
export const b2 = /[^a]/;
export const b3 = /[^\p{Lowercase_Letter}]/iu;
export const b4 = /[^[abc]]/v;
export const b5 = /[\d]/;
