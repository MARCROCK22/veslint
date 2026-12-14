// Reported.
export const a1 = /\b(?=a)(?:\d|b)/;
export const a2 = /a\b-?a/;
export const a3 = /a\b(a|-)/;
export const a4 = /a\ba*-/;
export const a5 = /a\b[a\q{foo|bar}]*-/v;
export const a6 = /(^|[\s\S])\b(?:a|-)/;
export const a7 = /(?=a)[^a]*b?/;
export const a8 = /(?!a)a*b/;
export const a9 = /(?=a)(?:b|(?:c|a))/;
export const a10 = /(?<=a)b?(?<!b)c/;
export const a11 = /a*(?<!a)/;
export const a12 = /(?:b|a)$a?/;
export const a13 = /\b(?:aa|\b(?:-|a))/;
export const a14 = new RegExp('a\\b-?a');
export const a15 = /a\b(?=-|a)(?:a|-)/;
export const a16 = /(?=a)b*?a/;
// Not reported.
export const b1 = /a\b-/;
export const b2 = /^a?/;
export const b3 = /(?:aa|a\b)-?a/;
export const b4 = /(?:^|[ ])\ba/;
export const b5 = /a(?=b)b/;
