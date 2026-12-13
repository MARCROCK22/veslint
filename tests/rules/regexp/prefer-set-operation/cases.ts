// Reported.
export const a1 = /(?!a)\w/v;
export const a2 = /\w(?<=\d)/v;
export const a3 = /(?!-)&/v;
export const a4 = /(?!\w)^?\s/v;
export const a5 = /&(?<!-)/v;
export const a6 = /b(?<!a)(?!c)\w(?<=d)/v;
export const a7 = /(?!(?:a))b|(?=[a-z])\p{L}x/v;
export const a8 = /(?!a)[a\q{bc}]/v;
export const a9 = new RegExp('(?!a)\\w', 'v');
// Not reported.
export const b1 = /(?!a)\w/u;
export const b2 = /\w(?!a)/v;
export const b3 = /(?!a|b)\w/v;
export const b4 = /(?![\q{ab}])\w/v;
export const b5 = /(?!a)b*/v;
