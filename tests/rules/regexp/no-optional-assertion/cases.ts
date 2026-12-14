// Reported.
export const a1 = /(?:\b|a)?/;
export const a2 = /(?:^)?a/;
export const a3 = /(?:\b(?=a))*/;
export const a4 = /(?:(?:\b)+|b)*?/;
export const a5 = /(?:a|(?:b|\b(?:^){2}))?/;
export const a6 = /(?:(?=a)|b){0,5}/;
export const a7 = new RegExp('(?:\\b)?');
// Not reported.
export const b1 = /(?:\ba)?/;
export const b2 = /(?:a\b)+/;
export const b3 = /(?:(?:\ba)+|b)?/;
export const b4 = /(?:\b|a)/;
