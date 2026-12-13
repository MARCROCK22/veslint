// Reported.
export const a1 = /👍/u;
export const a2 = /[👍]/v;
export const a3 = /👍+/u;
export const a4 = new RegExp('\\ud83d\\udc4d', 'u');
export const a5 = /[👍-👏]/u;
// Not reported.
export const b1 = /👍/;
export const b2 = /👍\u{1f44d}/u;
export const b3 = /\ud83d/u;
export const b4 = new RegExp('👍', 'u');
