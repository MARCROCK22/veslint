// Reported: characters of several code points, or surrogate pairs without the `u` flag, in a class.
export const a1 = /[👍]/;
export const a2 = /[👍]/u;
export const a3 = /[👶🏻]/u;
export const a4 = /[👨‍👩‍👦]/u;
export const a5 = /[👨‍👩‍👦🇯🇵a-z]/v;
export const a6 = /[^👨‍👩‍👦]/u;
export const a7 = /x[a👍b🇯🇵]y/;
export const a8 = /x[^^👍]y/;
export const a9 = /x[👍^]y/;
export const a10 = /[👍]+/;
export const a11 = /([❇️]|b)/;
export const a12 = /[क्षe]/u;
export const a13 = /[각각]/;
export const a14 = /[a[👨‍👩‍👦]\q{👶🏻}👶🏻]/v;
export const a15 = /[é-ü]/;
export const a16 = /[\👍]/;
export const a17 = /[👍-👎]/u;
export const a18 = /[\u{1f468}‍👩]/u;
// Reported: before a quantifier.
export const b1 = /👍+/;
export const b2 = /👨‍👩‍👦+/u;
export const b3 = /❇️{2}/;
export const b4 = /ab\u0301👶🏻*?/u;
export const b5 = /é?/;
export const b6 = /🇯🇵{2,3}/u;
// From strings.
export const c1 = new RegExp('[👍]');
export const c2 = new RegExp("x👍+");
export const c3 = new RegExp('[\u{1F44D}]');
export const c4 = new RegExp('[\r\n]');
export const c5 = new RegExp(`[👍]`);
export const c6 = new RegExp('[' + '👍]', 'u');
const piece = '👍';
export const c7 = new RegExp(piece + '+');
export const c8 = new RegExp(/👍+/.source, 'i');
// Not reported.
export const d1 = /👍+/u;
export const d2 = /[👎]/v;
export const d3 = /[\ud83d\udc4d]/;
export const d4 = /[é]/;
export const d5 = /(?:👨‍👩‍👦)+/u;
export const d6 = /[\r\n]/;
export const d7 = /[\q{👶🏻}]/v;
export const d8 = /\ud83d\udc4d+/;
